# Tests for each agent profile's model and effort: the settings file and the
# `ocnus profile` command (cli/lib/settings.sh), and the settings button
# that shows and changes them in Herdr. Sourced by test/run.sh.

settings() { printf '%s' "$HOME/.config/ocnus/settings.json"; }

# Every value in the settings file, one profile to a line: its name, model
# and effort.
all_values() {
  jq -r '.profiles | to_entries[] | "\(.key) \(.value.model) \(.value.effort)"' "$(settings)" 2>&1 | LC_ALL=C sort
}

# A settings file holding the JSON given.
settings_file() {
  mkdir -p "$HOME/.config/ocnus"
  printf '%s\n' "$1" > "$(settings)"
}

# Run `profile set` with the arguments given, which it must refuse with a
# message holding $1, leaving the settings file byte for byte as it was.
refuses_set() {
  local want=$1 before out
  shift
  before=$(cksum < "$(settings)")
  if out=$("$E" profile set "$@" 2>&1); then fail "profile set $* exited zero: $out"; fi
  case $out in *"$want"*) ;; *) fail "profile set $* did not say it takes $want: $out" ;; esac
  [ "$(cksum < "$(settings)")" = "$before" ] || fail "profile set $* changed the file: $(cat "$(settings)")"
}

# --- showing them -----------------------------------------------------------

case_profile_ls_shows_each_profile() {
  settings_made
  out=$("$E" profile ls) || fail "profile ls exited non-zero: $out"
  grep -Eq '^write-up +opus +xhigh +task new$' <<<"$out" || fail "no line for the write-up: $out"
  grep -Eq '^build +opus +xhigh +task build$' <<<"$out" || fail "no line for the build: $out"
  ! grep -Eq '^research ' <<<"$out" || fail "a line for the research profile, which is no more: $out"
  grep -Eq '^reviewer +opus +xhigh +the ocnus-reviewer subagent$' <<<"$out" || fail "no line for the reviewer: $out"
  grep -Eq '^verifier +opus +xhigh +the ocnus-verifier subagent$' <<<"$out" || fail "no line for the verifier: $out"
  [ "$(printf '%s\n' "$out" | grep -c '')" = 4 ] || fail "expected four lines: $out"
}

# The settings button draws this list as it comes, so the popup has no row
# for the research profile either.
case_profile_ls_json_lists_profiles_models_and_efforts() {
  settings_made
  out=$("$E" profile ls --json) || fail "profile ls --json exited non-zero: $out"
  [ "$(printf '%s\n' "$out" | grep -c '')" = 1 ] || fail "not one line: $out"
  printf '%s' "$out" | jq -e --arg f "$(settings)" '
    .file == $f
    and ([.profiles[] | .name] == ["write-up", "build", "reviewer", "verifier"])
    and ([.profiles[] | .model + " " + .effort] | unique == ["opus xhigh"])
    and ([.profiles[] | .for] == ["task new", "task build", "the ocnus-reviewer subagent", "the ocnus-verifier subagent"])
    and .models == ["fable", "opus", "sonnet", "haiku"]
    and .efforts == ["low", "medium", "high", "xhigh", "max"]' >/dev/null ||
    fail "the JSON does not list the profiles, models and efforts: $out"
}

# With no file, every profile is on the default, and the list says so.
case_profile_ls_defaults_with_no_file() {
  out=$("$E" profile ls) || fail "profile ls exited non-zero: $out"
  [ "$(printf '%s\n' "$out" | grep -Ec '^[a-z-]+ +opus +xhigh ')" = 4 ] || fail "not every profile is on opus at xhigh: $out"
  case $out in *"no $(settings)"*"ocnus update"*) ;; *) fail "did not say there is no file: $out" ;; esac
  out=$("$E" profile ls --json) || fail "profile ls --json exited non-zero: $out"
  printf '%s' "$out" | jq -e '[.profiles[] | .model + " " + .effort] == ["opus xhigh", "opus xhigh", "opus xhigh", "opus xhigh"]' >/dev/null ||
    fail "the JSON does not give the defaults: $out"
  [ ! -e "$(settings)" ] || fail "profile ls made the file"
}

# A profile, or a value, the file leaves out is the default.
case_profile_ls_defaults_a_missing_field() {
  settings_file '{"profiles":{"build":{"effort":"high"},"reviewer":{"model":"sonnet"}}}'
  out=$("$E" profile ls) || fail "profile ls exited non-zero: $out"
  grep -Eq '^build +opus +high ' <<<"$out" || fail "the build is not on opus at high: $out"
  grep -Eq '^reviewer +sonnet +xhigh ' <<<"$out" || fail "the reviewer is not on sonnet at xhigh: $out"
  grep -Eq '^write-up +opus +xhigh ' <<<"$out" || fail "the write-up is not on the defaults: $out"
  grep -Eq '^verifier +opus +xhigh ' <<<"$out" || fail "the verifier is not on the defaults: $out"
  settings_file '{}'
  out=$("$E" profile ls) || fail "profile ls exited non-zero with {}: $out"
  [ "$(printf '%s\n' "$out" | grep -Ec '^[a-z-]+ +opus +xhigh ')" = 4 ] || fail "{} is not every profile on the defaults: $out"
}

# A file that is not valid settings stops it, saying what is wrong.
case_profile_ls_says_what_is_wrong_with_the_file() {
  local body want
  while IFS='|' read -r body want; do
    settings_file "$body"
    if out=$("$E" profile ls 2>&1); then fail "profile ls exited zero with the file '$body': $out"; continue; fi
    case $out in *"$(settings) is not valid settings: $want"*) ;; *) fail "the file '$body' did not give '$want': $out" ;; esac
  done <<'EOF'
not json|it is not JSON
[1, 2]|it is not a JSON object
{"profiles":[]}|its "profiles" is not an object
{"profiles":{"planner":{"model":"opus"}}}|it names the profile "planner", which is not one of write-up, build, reviewer or verifier
{"profiles":{"build":"opus"}}|its profile "build" is a string, not an object
{"profiles":{"build":{"model":"gpt-5"}}}|the model of build is "gpt-5", which is not an alias (fable, opus, sonnet or haiku) or a full model name
{"profiles":{"build":{"model":7}}}|the model of build is 7
{"profiles":{"build":{"effort":"extreme"}}}|the effort of build is "extreme", which is not low, medium, high, xhigh or max
{} {}|it holds more than one JSON value
EOF
  : > "$(settings)"
  out=$("$E" profile ls 2>&1) && fail "profile ls exited zero with an empty file"
  case $out in *"is not valid settings: it is empty"*) ;; *) fail "an empty file did not say so: $out" ;; esac
}

# --- changing them ----------------------------------------------------------

case_profile_set_changes_one_value() {
  settings_made
  before=$(all_values)
  out=$("$E" profile set build effort high) || fail "profile set exited non-zero: $out"
  case $out in *"build"*"effort is high"*"task build"*) ;; *) fail "did not say what changed and what it reaches: $out" ;; esac
  want=$(printf '%s\n' "$before" | sed 's/^build opus xhigh$/build opus high/')
  [ "$(all_values)" = "$want" ] || fail "the file is not the build at high with the rest as it was: $(cat "$(settings)")"
  out=$("$E" profile ls)
  grep -Eq '^build +opus +high +task build$' <<<"$out" || fail "profile ls does not show the change: $out"
  "$E" profile set write-up model sonnet >/dev/null || fail "profile set of the write-up's model exited non-zero"
  out=$("$E" profile ls)
  grep -Eq '^write-up +sonnet +xhigh ' <<<"$out" || fail "profile ls does not show the write-up on sonnet: $out"
  grep -Eq '^build +opus +high ' <<<"$out" || fail "the second change undid the first: $out"
}

# The research profile is no more: a researched card runs on the
# write-up's. Setting it is refused, saying so, whether the file still
# names it, as every file install made before it went does, or not, and
# the file is left as it was.
case_profile_set_refuses_the_research_profile() {
  local want="There is no research profile any more: a researched card's research step runs in its write-up session, on the write-up profile."
  settings_made
  refuses_set "$want" research model opus
  refuses_set "$want" research effort high
  settings_file '{"profiles":{"write-up":{"model":"sonnet","effort":"high"},"research":{"model":"haiku","effort":"low"}}}'
  refuses_set "$want" research model opus
  refuses_set 'ocnus profile set write-up' research effort high
}

# A settings file made before the research profile went still names it.
# It loads as before: the entry is read past, never refused, and left in
# the file, which a change to another profile keeps as it is.
case_profile_an_old_file_with_research_loads() {
  local out
  settings_file '{
  "profiles": {
    "write-up": { "model": "opus", "effort": "xhigh" },
    "build": { "model": "sonnet", "effort": "high" },
    "research": { "model": "haiku", "effort": "low" },
    "reviewer": { "model": "opus", "effort": "xhigh" },
    "verifier": { "model": "opus", "effort": "xhigh" }
  }
}'
  out=$("$E" profile ls 2>&1) || fail "profile ls refused a file that still names research: $out"
  [ "$(printf '%s\n' "$out" | grep -c '')" = 4 ] || fail "expected four lines: $out"
  ! grep -Eq '^research ' <<<"$out" || fail "a line for the research profile, which is no more: $out"
  grep -Eq '^write-up +opus +xhigh +task new$' <<<"$out" || fail "the write-up is not as the file has it: $out"
  grep -Eq '^build +sonnet +high +task build$' <<<"$out" || fail "the build is not as the file has it: $out"
  out=$("$E" profile ls --json 2>&1) || fail "profile ls --json refused the file: $out"
  printf '%s' "$out" | jq -e '[.profiles[] | .name] == ["write-up", "build", "reviewer", "verifier"]' >/dev/null ||
    fail "profile ls --json does not list the four profiles: $out"
  "$E" profile set write-up effort high >/dev/null || fail "profile set refused a file that still names research"
  [ "$(all_values)" = "$(printf '%s\n' 'build sonnet high' 'research haiku low' 'reviewer opus xhigh' 'verifier opus xhigh' 'write-up opus high')" ] ||
    fail "the file is not the write-up at high with the research entry kept: $(cat "$(settings)")"
}

# With no file yet, the change makes one that names every profile.
case_profile_set_makes_a_missing_file() {
  "$E" profile set verifier effort low >/dev/null || fail "profile set exited non-zero with no file"
  [ "$(all_values)" = "$(printf '%s\n' 'build opus xhigh' 'reviewer opus xhigh' 'verifier opus low' 'write-up opus xhigh')" ] ||
    fail "the file made is not the defaults with the verifier at low: $(cat "$(settings)" 2>&1)"
}

case_profile_set_takes_a_full_model_name() {
  settings_made
  local m
  for m in claude-opus-5-5 'claude-sonnet-5-5[1m]' claude-haiku-4.5-20251001 fable haiku; do
    "$E" profile set build model "$m" >/dev/null || fail "profile set refused the model $m"
    [ "$(jq -r '.profiles.build.model' "$(settings)")" = "$m" ] || fail "the file does not hold $m: $(cat "$(settings)")"
  done
  out=$("$E" profile ls --json)
  printf '%s' "$out" | jq -e '.profiles[1].model == "haiku"' >/dev/null || fail "profile ls --json does not show it: $out"
}

case_profile_set_refuses_an_unknown_effort() {
  settings_made
  local e
  for e in extreme HIGH '' 'high ' 'low medium'; do refuses_set 'low, medium, high, xhigh or max' build effort "$e"; done
}

case_profile_set_refuses_an_unknown_model() {
  settings_made
  local m
  for m in gpt-5 Opus claude- claude-Opus-5 'claude-opus-5-5[2m]' 'opus;rm' '' 'opus sonnet' ../opus; do
    refuses_set 'an alias (fable, opus, sonnet or haiku) or a full model name' build model "$m"
  done
}

# The defect pass's subagent is no profile to set either: it runs on Opus,
# as its source says.
case_profile_set_refuses_an_unknown_profile() {
  settings_made
  local p
  for p in planner Build '' 'write-up build' ocnus-build Research ocnus-research defects ocnus-defects; do
    refuses_set 'write-up, build, reviewer or verifier' "$p" effort high
  done
  refuses_set 'model or effort' build temperature high
  refuses_set 'usage: ocnus profile set' build effort
  refuses_set 'usage: ocnus profile set' build effort high extra
}

# A broken file is not mended by a change on top of it.
case_profile_set_refuses_a_broken_file() {
  settings_file '{"profiles":{"planner":{}}}'
  refuses_set 'it names the profile "planner"' build effort high
}

# On a clone, a change to the reviewer's or the verifier's writes its file
# again, and leaves the other one as it was.
case_profile_set_rewrites_the_reviewer() {
  stub_core
  "$E" install >/dev/null
  local ag=$HOME/.claude/agents verifier
  verifier=$(cat "$ag/ocnus-verifier.md")
  out=$("$E" profile set reviewer model sonnet) || fail "profile set exited non-zero: $out"
  grep -qx 'model: sonnet' "$ag/ocnus-reviewer.md" || fail "the reviewer is not on sonnet: $(cat "$ag/ocnus-reviewer.md")"
  grep -qx 'effort: xhigh' "$ag/ocnus-reviewer.md" || fail "the reviewer's effort changed: $(cat "$ag/ocnus-reviewer.md")"
  [ "$(cat "$ag/ocnus-verifier.md")" = "$verifier" ] || fail "the verifier was changed"
  case $out in *"wrote    agents/ocnus-reviewer.md (sonnet, xhigh effort)"*) ;; *) fail "did not say it wrote the reviewer: $out" ;; esac
  "$E" profile set verifier effort max >/dev/null || fail "profile set of the verifier exited non-zero"
  grep -qx 'effort: max' "$ag/ocnus-verifier.md" || fail "the verifier is not at max: $(cat "$ag/ocnus-verifier.md")"
  "$E" status >/dev/null || fail "status exited non-zero after the changes"
}

# --- archiving merged cards -------------------------------------------------

# Whether `linear archive` and its --json form both say archiving is $1 (on
# or off), the JSON naming the settings file.
archive_says() {
  local want=$1 json=false out
  [ "$want" = off ] || json=true
  out=$("$E" linear archive 2>&1) || { fail "linear archive exited non-zero: $out"; return; }
  case $out in "Archiving is $want"*) ;; *) fail "linear archive did not say archiving is $want: $out" ;; esac
  out=$("$E" linear archive --json 2>&1) || { fail "linear archive --json exited non-zero: $out"; return; }
  [ "$(printf '%s\n' "$out" | grep -c '')" = 1 ] || fail "linear archive --json is not one line: $out"
  printf '%s' "$out" | jq -e --arg f "$(settings)" --argjson on "$json" '.file == $f and .archive == $on' >/dev/null ||
    fail "linear archive --json does not say $json for $(settings): $out"
}

# Run `linear archive` with the arguments given, which it must refuse with a
# message holding $1, leaving the settings file byte for byte as it was.
refuses_archive() {
  local want=$1 before out
  shift
  before=$(cksum < "$(settings)")
  if out=$("$E" linear archive "$@" 2>&1); then fail "linear archive $* exited zero: $out"; fi
  case $out in *"$want"*) ;; *) fail "linear archive $* did not say $want: $out" ;; esac
  [ "$(cksum < "$(settings)")" = "$before" ] || fail "linear archive $* changed the file: $(cat "$(settings)")"
}

# Archiving is off with no file, and with the file install makes, which has
# no "archive" in it; update adds none either.
case_linear_archive_is_off_by_default() {
  archive_says off
  [ ! -e "$(settings)" ] || fail "linear archive made the file"
  settings_made
  archive_says off
  jq -e 'has("archive") | not' "$(settings)" >/dev/null || fail "install wrote \"archive\": $(cat "$(settings)")"
  "$E" update --no-pull >/dev/null || fail "update exited non-zero"
  archive_says off
  jq -e 'has("archive") | not' "$(settings)" >/dev/null || fail "update wrote \"archive\": $(cat "$(settings)")"
}

# on and off set "archive" in the file, and every profile stays as it was.
case_linear_archive_on_and_off_keep_the_profiles() {
  settings_made
  "$E" profile set build effort high >/dev/null || fail "could not set the build's effort to start from"
  "$E" profile set reviewer model sonnet >/dev/null || fail "could not set the reviewer's model to start from"
  local before
  before=$(jq -c '.profiles' "$(settings)")
  out=$("$E" linear archive on) || fail "linear archive on exited non-zero: $out"
  case $out in "Archiving is on"*) ;; *) fail "linear archive on did not say archiving is on: $out" ;; esac
  [ "$(jq -c '.archive' "$(settings)")" = true ] || fail "the file does not hold \"archive\": true: $(cat "$(settings)")"
  [ "$(jq -c '.profiles' "$(settings)")" = "$before" ] || fail "linear archive on changed the profiles: $(cat "$(settings)")"
  archive_says on
  out=$("$E" linear archive off) || fail "linear archive off exited non-zero: $out"
  case $out in "Archiving is off"*) ;; *) fail "linear archive off did not say archiving is off: $out" ;; esac
  [ "$(jq -c '.archive' "$(settings)")" = false ] || fail "the file does not hold \"archive\": false: $(cat "$(settings)")"
  [ "$(jq -c '.profiles' "$(settings)")" = "$before" ] || fail "linear archive off changed the profiles: $(cat "$(settings)")"
  archive_says off
  "$E" profile ls >/dev/null || fail "profile ls exited non-zero after the changes"
}

# With no file yet, turning it on makes one, with every profile on the
# defaults.
case_linear_archive_on_makes_a_missing_file() {
  "$E" linear archive on >/dev/null || fail "linear archive on exited non-zero with no file"
  [ "$(jq -c '.archive' "$(settings)" 2>&1)" = true ] || fail "the file made does not hold \"archive\": true: $(cat "$(settings)" 2>&1)"
  [ "$(all_values)" = "$(printf '%s\n' 'build opus xhigh' 'reviewer opus xhigh' 'verifier opus xhigh' 'write-up opus xhigh')" ] ||
    fail "the file made does not name every profile on the defaults: $(cat "$(settings)" 2>&1)"
  archive_says on
}

# Anything but on or off, or nothing, is refused, and the file is left as it
# was.
case_linear_archive_refuses_anything_else() {
  settings_made
  local v
  for v in yes true ON On 1 '' 'on off' --on; do refuses_archive 'on or off' "$v"; done
  refuses_archive 'usage: ocnus linear archive' on --json
  refuses_archive 'usage: ocnus linear archive' --json on
  refuses_archive 'usage: ocnus linear archive' on off
  "$E" linear archive on >/dev/null
  refuses_archive 'on or off' yes
  [ "$(jq -c '.archive' "$(settings)")" = true ] || fail "a refusal undid the setting: $(cat "$(settings)")"
}

# An "archive" that is not true or false makes the file not valid settings:
# linear archive and status say so, and nothing mends it on top.
case_linear_archive_says_a_broken_value() {
  stub_core
  "$E" install >/dev/null
  local body want
  while IFS='|' read -r body want; do
    settings_file "$body"
    if out=$("$E" linear archive 2>&1); then fail "linear archive exited zero with the file '$body': $out"; continue; fi
    case $out in *"$(settings) is not valid settings: $want"*) ;; *) fail "the file '$body' did not give '$want': $out" ;; esac
    if out=$("$E" status 2>&1); then fail "status exited zero with the file '$body'"; fi
    case $out in *"problem    $(settings) is not valid settings: $want"*) ;; *) fail "status did not report '$want': $out" ;; esac
    refuses_archive "$want" on
  done <<'EOF'
{"archive":"yes"}|its "archive" is "yes", which is not true or false
{"archive":1,"profiles":{}}|its "archive" is 1, which is not true or false
{"archive":null}|its "archive" is null, which is not true or false
EOF
  settings_file '{"archive":true,"profiles":{"build":{"effort":"high"}}}'
  "$E" status >/dev/null || fail "status reported a file with \"archive\": true"
  "$E" profile ls >/dev/null || fail "profile ls refused a file with \"archive\": true"
}

# --- where a team's cards go: linear moves ----------------------------------

# The file's checksum, or none when there is no file.
file_sum() { if [ -e "$1" ]; then cksum < "$1"; else echo none; fi; }

# Run `linear moves` with the arguments given, which it must refuse with a
# message holding $1, leaving the settings file byte for byte as it was, or
# not there when there was none.
refuses_moves() {
  local want=$1 before out
  shift
  before=$(file_sum "$(settings)")
  if out=$("$E" linear moves "$@" 2>&1); then fail "linear moves $* exited zero: $out"; fi
  case $out in *"$want"*) ;; *) fail "linear moves $* did not say $want: $out" ;; esac
  [ "$(file_sum "$(settings)")" = "$before" ] || fail "linear moves $* changed the file: $(cat "$(settings)" 2>&1)"
}

# `linear moves <team>` shows where the team's cards go at each of the seven
# moves: by ocnus's own rule, or by the team's map, and never by another
# team's. It only reads the file: it makes none, and asks Linear nothing.
case_linear_moves_shows_the_seven_moves() {
  saved_key; stub_linear
  out=$("$E" linear moves abc) || fail "linear moves exited non-zero with no file: $out"
  [ ! -e "$(settings)" ] || fail "linear moves made the file"
  [ "$(printf '%s\n' "$out" | head -n 1)" = "Where team ABC's cards go in Linear at each move:" ] || fail "did not open with the team: $out"
  local move
  grep -Eq "^  merged +the team's first completed status, such as Done \(ocnus's own rule\)$" <<<"$out" ||
    fail "no line for merged on ocnus's own rule: $out"
  ! grep -q 'cannot map' <<<"$out" || fail "says of a move that a team cannot map it: $out"
  for move in written-up built reviewed; do
    grep -Eq "^  $move +where it is \(ocnus's own rule\)$" <<<"$out" || fail "no line for $move staying where it is: $out"
  done
  grep -Eq "^  approved +the team's first not-started status, such as Todo \(ocnus's own rule\)$" <<<"$out" ||
    fail "no line for approved on the team's first not-started status: $out"
  grep -Eq "^  started +the team's first started status, such as In Progress \(ocnus's own rule\)$" <<<"$out" ||
    fail "no line for started on the team's first started status: $out"
  grep -Eq "^  prs-open +the team's last started status, such as In Review \(ocnus's own rule\)$" <<<"$out" ||
    fail "no line for prs-open on the team's last started status: $out"
  [ "$(printf '%s\n' "$out" | grep -c '^  [a-z-]* ')" = 7 ] || fail "did not show seven moves: $out"
  case $out in
    *'A team can map each of these moves: ocnus linear moves ABC <move> <status|leave> sets one'*) ;;
    *) fail "did not say a team can map each move: $out" ;;
  esac
  team_map ABC built 'Code Review' prs-open leave merged 'Ready to Deploy'
  team_map ABC written-up 'Needs Approval' approved 'Ready for Dev' started leave
  team_map XYZ reviewed QA
  out=$("$E" linear moves ABC) || fail "linear moves exited non-zero with a map: $out"
  grep -Eq "^  written-up +Needs Approval \(ABC's map\)$" <<<"$out" || fail "did not show written-up going to Needs Approval: $out"
  grep -Eq "^  approved +Ready for Dev \(ABC's map\)$" <<<"$out" || fail "did not show approved going to Ready for Dev: $out"
  grep -Eq "^  started +where it is \(ABC's map: leave\)$" <<<"$out" || fail "did not show started on leave: $out"
  grep -Eq "^  built +Code Review \(ABC's map\)$" <<<"$out" || fail "did not show built going to Code Review: $out"
  grep -Eq "^  prs-open +where it is \(ABC's map: leave\)$" <<<"$out" || fail "did not show prs-open on leave: $out"
  grep -Eq "^  merged +Ready to Deploy \(ABC's map\)$" <<<"$out" || fail "did not show merged going to Ready to Deploy: $out"
  grep -Eq "^  reviewed +where it is \(ocnus's own rule\)$" <<<"$out" || fail "took another team's map for reviewed: $out"
  [ "$(curl_count)" = 0 ] || fail "asked Linear: $(curl_calls)"
}

# A team maps the three moves from the write-up to the start as it maps the
# others: written-up and approved to a status, by its name, checked with
# Linear and saved as Linear spells it, and started to leave, which asks
# Linear nothing. --clear puts one back to ocnus's own rule, which the
# command names.
case_linear_moves_sets_the_moves_from_the_write_up_to_the_start() {
  settings_made
  linear_for_moves "$(team_states_answer ABC "$GATED_STATUSES")"
  out=$("$E" linear moves ABC written-up 'needs approval') || fail "linear moves exited non-zero for written-up: $out"
  [ "$out" = "Team ABC's cards go to Needs Approval now once the write-up phase asks you to approve the card (written-up)." ] ||
    fail "did not say where the cards go once written up: $out"
  out=$("$E" linear moves ABC approved 'Ready for Dev') || fail "linear moves exited non-zero for approved: $out"
  [ "$out" = "Team ABC's cards go to Ready for Dev now once your approval is recorded (approved)." ] ||
    fail "did not say where the cards go once approved: $out"
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not 2: $(curl_calls)"
  out=$("$E" linear moves ABC started leave) || fail "linear moves exited non-zero for started: $out"
  [ "$out" = "Team ABC's cards stay where they are now once task start has opened its tab (started)." ] ||
    fail "did not say the cards stay where they are once started: $out"
  [ "$(curl_count)" = 2 ] || fail "asked Linear for leave: $(curl_calls)"
  [ "$(jq -c '.teams' "$(settings)")" = '{"ABC":{"moves":{"written-up":"Needs Approval","approved":"Ready for Dev","started":"leave"}}}' ] ||
    fail "did not save the three moves: $(cat "$(settings)")"
  out=$("$E" linear moves ABC approved --clear) || fail "linear moves exited non-zero for --clear: $out"
  [ "$out" = "Team ABC's cards go where ocnus's own rule puts them again once your approval is recorded (approved): the team's first not-started status, such as Todo." ] ||
    fail "did not say the cards go by ocnus's own rule again: $out"
  [ "$(jq -c '.teams' "$(settings)")" = '{"ABC":{"moves":{"written-up":"Needs Approval","started":"leave"}}}' ] ||
    fail "did not clear approved alone: $(cat "$(settings)")"
  [ -z "$(changes_sent)" ] || fail "asked Linear to change something: $(changes_sent)"
}

# A team maps merged, the move once a card's merge is recorded, as it maps
# the others: to a status, by its name, checked with Linear and saved as
# Linear spells it, such as Ready to Deploy, which is not a completed status,
# or to leave, which asks Linear nothing. --clear puts it back to ocnus's own
# rule, the team's first completed status.
case_linear_moves_sets_merged() {
  settings_made
  linear_for_moves "$(team_states_answer ABC)"
  out=$("$E" linear moves ABC merged 'ready to deploy') || fail "linear moves exited non-zero for merged: $out"
  [ "$out" = "Team ABC's cards go to Ready to Deploy now once its merge is recorded (merged)." ] ||
    fail "did not say where the cards go once merged: $out"
  [ "$(jq -c '.teams' "$(settings)")" = '{"ABC":{"moves":{"merged":"Ready to Deploy"}}}' ] ||
    fail "did not save Ready to Deploy as Linear spells it: $(cat "$(settings)")"
  out=$("$E" linear moves ABC) || fail "linear moves exited non-zero: $out"
  grep -Eq "^  merged +Ready to Deploy \(ABC's map\)$" <<<"$out" || fail "does not show merged going to Ready to Deploy: $out"
  out=$("$E" linear moves ABC merged leave) || fail "linear moves exited non-zero for leave: $out"
  [ "$out" = "Team ABC's cards stay where they are now once its merge is recorded (merged)." ] ||
    fail "did not say the cards stay where they are once merged: $out"
  [ "$(jq -c '.teams' "$(settings)")" = '{"ABC":{"moves":{"merged":"leave"}}}' ] || fail "did not save leave: $(cat "$(settings)")"
  out=$("$E" linear moves ABC merged --clear) || fail "linear moves exited non-zero for --clear: $out"
  [ "$out" = "Team ABC's cards go where ocnus's own rule puts them again once its merge is recorded (merged): the team's first completed status, such as Done." ] ||
    fail "did not say the cards go by ocnus's own rule again: $out"
  jq -e 'has("teams") | not' "$(settings)" >/dev/null || fail "left \"teams\" in the file: $(cat "$(settings)")"
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not 1: $(curl_calls)"
  [ -z "$(changes_sent)" ] || fail "asked Linear to change something: $(changes_sent)"
}

# A status is set by its name, checked with Linear and saved as Linear spells
# it, and the rest of the file stays as it was. The team's key may be given in
# lower case.
case_linear_moves_sets_a_status_by_its_name() {
  settings_made
  "$E" linear archive on >/dev/null || fail "could not turn archiving on to start from"
  local rest
  rest=$(jq -cS 'del(.teams)' "$(settings)")
  linear_for_moves "$(team_states_answer ABC)"
  out=$("$E" linear moves ABC prs-open 'code review') || fail "linear moves exited non-zero: $out"
  [ "$out" = "Team ABC's cards go to Code Review now once every pull request is open (prs-open)." ] ||
    fail "did not say where the cards go now: $out"
  [ "$(jq -r '.teams.ABC.moves["prs-open"]' "$(settings)")" = 'Code Review' ] ||
    fail "did not save Code Review as Linear spells it: $(cat "$(settings)")"
  [ "$(jq -cS 'del(.teams)' "$(settings)")" = "$rest" ] || fail "changed the rest of the file: $(cat "$(settings)")"
  [ "$(curl_count)" = 1 ] || fail "asked Linear $(curl_count) times, not 1: $(curl_calls)"
  grep -qF '"variables":{"team":"ABC"}' <<<"$(curl_calls)" || fail "did not ask for team ABC's statuses: $(curl_calls)"
  [ -z "$(changes_sent)" ] || fail "asked Linear to change something: $(changes_sent)"
  out=$("$E" linear moves abc built qa) || fail "linear moves exited non-zero for a team in lower case: $out"
  [ "$(jq -c '.teams' "$(settings)")" = '{"ABC":{"moves":{"prs-open":"Code Review","built":"QA"}}}' ] ||
    fail "did not save QA for built beside Code Review for prs-open: $(cat "$(settings)")"
  out=$("$E" linear moves ABC) || fail "linear moves exited non-zero: $out"
  grep -Eq "^  prs-open +Code Review \(ABC's map\)$" <<<"$out" || fail "does not show prs-open going to Code Review: $out"
  grep -Eq "^  built +QA \(ABC's map\)$" <<<"$out" || fail "does not show built going to QA: $out"
}

# leave sets a move to leave the cards where they are, with no question to
# Linear, and --clear takes one off the map, back to ocnus's own rule. Once
# the last is off, the file has no "teams", and the rest is as it was.
# Clearing a move the team does not map leaves the file as it is.
case_linear_moves_sets_leave_and_clears_a_move() {
  settings_made
  saved_key; stub_linear
  local before sum
  before=$(jq -cS . "$(settings)")
  out=$("$E" linear moves ABC reviewed leave) || fail "linear moves exited non-zero for leave: $out"
  [ "$out" = "Team ABC's cards stay where they are now once the review step hands off done (reviewed)." ] ||
    fail "did not say the cards stay where they are: $out"
  [ "$(jq -c '.teams' "$(settings)")" = '{"ABC":{"moves":{"reviewed":"leave"}}}' ] || fail "did not save leave: $(cat "$(settings)")"
  "$E" linear moves ABC prs-open leave >/dev/null || fail "linear moves exited non-zero for a second leave"
  out=$("$E" linear moves ABC reviewed --clear) || fail "linear moves exited non-zero for --clear: $out"
  [ "$out" = "Team ABC's cards go where ocnus's own rule puts them again once the review step hands off done (reviewed): where it is." ] ||
    fail "did not say the cards go by ocnus's own rule again: $out"
  [ "$(jq -c '.teams' "$(settings)")" = '{"ABC":{"moves":{"prs-open":"leave"}}}' ] || fail "did not clear reviewed alone: $(cat "$(settings)")"
  sum=$(file_sum "$(settings)")
  out=$("$E" linear moves ABC built --clear) || fail "clearing a move the team does not map exited non-zero: $out"
  case $out in *"maps nothing for built"*) ;; *) fail "did not say the team maps nothing for built: $out" ;; esac
  [ "$(file_sum "$(settings)")" = "$sum" ] || fail "clearing a move the team does not map changed the file: $(cat "$(settings)")"
  "$E" linear moves ABC prs-open --clear >/dev/null || fail "linear moves exited non-zero for the last --clear"
  jq -e 'has("teams") | not' "$(settings)" >/dev/null || fail "left \"teams\" in the file: $(cat "$(settings)")"
  [ "$(jq -cS . "$(settings)")" = "$before" ] || fail "the rest of the file is not as it was: $(cat "$(settings)")"
  [ "$(curl_count)" = 0 ] || fail "asked Linear: $(curl_calls)"
}

# A name the team does not have in Linear is refused, naming it and the
# team's statuses, and so is a team Linear does not have, and a check Linear
# cannot answer; each leaves the file byte for byte as it was.
case_linear_moves_refuses_a_status_the_team_lacks() {
  settings_made
  team_map ABC built 'Code Review'
  linear_for_moves "$(team_states_answer ABC)" "$(team_states_answer ABC)" "$(team_states_answer '')"
  refuses_moves "team ABC has no status named 'Staging' in Linear" ABC prs-open Staging
  refuses_moves 'Backlog, Todo, In Progress, Code Review, QA, Ready to Deploy, Done, Canceled' ABC prs-open Staging
  refuses_moves 'Linear has no team with the key ABC' ABC prs-open QA
  echo 6 > "$TMP/linear/exit"
  refuses_moves 'could not reach Linear' ABC prs-open QA
  unset LINEAR_API_KEY
  refuses_moves 'no Linear key is saved' ABC prs-open QA
  [ -z "$(changes_sent)" ] || fail "asked Linear to change something: $(changes_sent)"
}

# A team maps every move, so what it cannot map is a word that is not a
# move: that is refused, naming the moves, and so are a team key that is not
# one, and any other number of words, each naming what is wrong, with the
# file as it was and no question to Linear. completed, where a card that
# merged nothing goes, is no move.
case_linear_moves_refuses_what_a_team_cannot_map() {
  settings_made
  saved_key; stub_linear
  refuses_moves "'completed' is not a move" ABC completed leave
  refuses_moves "'todo' is not a move" ABC todo leave
  refuses_moves 'The moves are written-up, approved, started, built, reviewed, prs-open and merged' ABC todo leave
  refuses_moves "'ABC-1' is not a Linear team key" ABC-1 prs-open leave
  refuses_moves "'ABC-1' is not a Linear team key" ABC-1
  refuses_moves "'--json' is not a status's name, leave or --clear" ABC prs-open --json
  refuses_moves 'usage: ocnus linear moves' ABC prs-open ''
  refuses_moves 'usage: ocnus linear moves' ABC prs-open
  refuses_moves 'usage: ocnus linear moves' ABC prs-open leave more
  refuses_moves 'usage: ocnus linear moves'
  [ "$(curl_count)" = 0 ] || fail "asked Linear: $(curl_calls)"
}

# A "teams" that is not each team's map makes the file not valid settings:
# linear moves and status say so, nothing mends it on top, and the other
# commands that read the settings refuse it too.
case_linear_moves_says_a_broken_map() {
  stub_core
  "$E" install >/dev/null
  local body want
  while IFS='|' read -r body want; do
    settings_file "$body"
    if out=$("$E" linear moves ABC 2>&1); then fail "linear moves exited zero with the file '$body': $out"; continue; fi
    case $out in *"$(settings) is not valid settings: $want"*) ;; *) fail "the file '$body' did not give '$want': $out" ;; esac
    if out=$("$E" status 2>&1); then fail "status exited zero with the file '$body'"; fi
    case $out in *"problem    $(settings) is not valid settings: $want"*) ;; *) fail "status did not report '$want': $out" ;; esac
    "$E" profile ls >/dev/null 2>&1 && fail "profile ls took the file '$body'"
    refuses_moves "$want" ABC prs-open leave
  done <<'EOF'
{"teams":5}|its "teams" is 5, which is not an object like {"ABC":{"moves":{"prs-open":"leave"}}}
{"teams":{"abc":{"moves":{}}}}|its "teams" names "abc", which is not a Linear team key in upper case, like ABC
{"teams":{"ABC":[]}}|its "teams" has ABC as [], which is not an object like {"moves":{"prs-open":"leave"}}
{"teams":{"ABC":{"colour":"red"}}}|its "teams" gives ABC "colour", which a team does not have: a team has "moves" alone
{"teams":{"ABC":{"moves":"QA"}}}|its "teams" has ABC's "moves" as "QA", which is not an object like {"prs-open":"leave"}
{"teams":{"ABC":{"moves":{"todo":"QA"}}}}|its "teams" maps ABC's "todo", which is not a move: the moves are written-up, approved, started, built, reviewed, prs-open and merged
{"teams":{"ABC":{"moves":{"completed":"QA"}}}}|its "teams" maps ABC's "completed", which is not a move: the moves are written-up, approved, started, built, reviewed, prs-open and merged
{"teams":{"ABC":{"moves":{"prs-open":5}}}}|its "teams" maps ABC's prs-open to 5, which is not the name of a status or leave
{"teams":{"ABC":{"moves":{"prs-open":" "}}}}|its "teams" maps ABC's prs-open to " ", which is not the name of a status or leave
{"teams":{"ABC":{"moves":{"approved":["Todo"]}}}}|its "teams" maps ABC's approved to ["Todo"], which is not the name of a status or leave
EOF
  settings_file '{"teams":{"ABC":{"moves":{"written-up":"Needs Approval","approved":"Ready for Dev","started":"leave","built":"Code Review","prs-open":"leave"}}},"profiles":{"build":{"effort":"high"}}}'
  "$E" status >/dev/null || fail "status reported a file with a good map"
  "$E" profile ls >/dev/null || fail "profile ls refused a file with a good map"
}

# --- how test runs use the processors ---------------------------------------

# Whether `ocnus tests` and its --json form both say the test runs $1:
# share or queue, the JSON naming the settings file and the machines a run
# may be sent to.
tests_says() {
  local want out
  case $1 in
    share) want='Test runs share the processors' ;;
    queue) want='Test runs go one at a time' ;;
  esac
  out=$("$E" tests 2>&1) || { fail "tests exited non-zero: $out"; return; }
  case $out in "$want:"*) ;; *) fail "tests did not say '$want': $out" ;; esac
  out=$("$E" tests --json 2>&1) || { fail "tests --json exited non-zero: $out"; return; }
  [ "$(printf '%s\n' "$out" | grep -c '')" = 1 ] || fail "tests --json is not one line: $out"
  printf '%s' "$out" | jq -e --arg f "$(settings)" --arg v "$1" '.file == $f and .tests == $v and (.hosts | type) == "object" and (.send | type) == "boolean" and length == 4' >/dev/null ||
    fail "tests --json does not say $1 for $(settings): $out"
}

# Run `tests` with the arguments given, which it must refuse with a message
# holding $1, leaving the settings file byte for byte as it was.
refuses_tests() {
  local want=$1 before out
  shift
  before=$(cksum < "$(settings)")
  if out=$("$E" tests "$@" 2>&1); then fail "tests $* exited zero: $out"; fi
  case $out in *"$want"*) ;; *) fail "tests $* did not say $want: $out" ;; esac
  [ "$(cksum < "$(settings)")" = "$before" ] || fail "tests $* changed the file: $(cat "$(settings)")"
}

# The runs share with no file, and with the file install makes, which has no
# "tests" in it; update adds none either.
case_tests_share_by_default() {
  tests_says share
  [ ! -e "$(settings)" ] || fail "tests made the file"
  settings_made
  tests_says share
  jq -e 'has("tests") | not' "$(settings)" >/dev/null || fail "install wrote \"tests\": $(cat "$(settings)")"
  "$E" update --no-pull >/dev/null || fail "update exited non-zero"
  tests_says share
  jq -e 'has("tests") | not' "$(settings)" >/dev/null || fail "update wrote \"tests\": $(cat "$(settings)")"
}

# share and queue set "tests" in the file, and every profile, and "archive",
# stay as they were.
case_tests_share_and_queue_keep_the_rest() {
  settings_made
  "$E" profile set build effort high >/dev/null || fail "could not set the build's effort to start from"
  "$E" linear archive on >/dev/null || fail "could not turn archiving on to start from"
  local before
  before=$(jq -c '{profiles, archive}' "$(settings)")
  out=$("$E" tests queue) || fail "tests queue exited non-zero: $out"
  case $out in "Test runs go one at a time now"*) ;; *) fail "tests queue did not say the runs go one at a time: $out" ;; esac
  [ "$(jq -c '.tests' "$(settings)")" = '"queue"' ] || fail "the file does not hold \"tests\": \"queue\": $(cat "$(settings)")"
  [ "$(jq -c '{profiles, archive}' "$(settings)")" = "$before" ] || fail "tests queue changed the rest: $(cat "$(settings)")"
  tests_says queue
  out=$("$E" tests share) || fail "tests share exited non-zero: $out"
  case $out in "Test runs share the processors now"*) ;; *) fail "tests share did not say the runs share: $out" ;; esac
  [ "$(jq -c '.tests' "$(settings)")" = '"share"' ] || fail "the file does not hold \"tests\": \"share\": $(cat "$(settings)")"
  [ "$(jq -c '{profiles, archive}' "$(settings)")" = "$before" ] || fail "tests share changed the rest: $(cat "$(settings)")"
  tests_says share
  "$E" profile ls >/dev/null || fail "profile ls exited non-zero after the changes"
  archive_says on
}

# Whether `tests fast` and its --json form both list the cards given, in
# that order, and the file holds them as its "fast", or holds no "fast" when
# none is given.
fast_says() {
  local want out
  want=$(printf '%s\n' "$@" | jq -R . | jq -sc .)
  [ "$#" -gt 0 ] || want='[]'
  out=$("$E" tests fast 2>&1) || { fail "tests fast exited non-zero: $out"; return; }
  if [ "$#" = 0 ]; then
    case $out in "No card is on the fast track."*) ;; *) fail "tests fast did not say no card is on it: $out" ;; esac
    jq -e 'has("fast") | not' "$(settings)" >/dev/null || fail "the file still holds \"fast\": $(cat "$(settings)")"
  else
    case $out in "On the fast track: $(printf '%s, ' "$@" | sed 's/, $//')."*) ;; *) fail "tests fast did not list $*: $out" ;; esac
    [ "$(jq -c '.fast' "$(settings)")" = "$want" ] || fail "the file does not hold \"fast\": $want: $(cat "$(settings)")"
  fi
  out=$("$E" tests fast --json 2>&1) || { fail "tests fast --json exited non-zero: $out"; return; }
  [ "$(printf '%s\n' "$out" | grep -c '')" = 1 ] || fail "tests fast --json is not one line: $out"
  [ "$(jq -c --arg f "$(settings)" --argjson want "$want" '.file == $f and .fast == $want and (.tests | type) == "string"' <<< "$out" 2>&1)" = true ] ||
    fail "tests fast --json did not give the file and the cards $want: $out"
}

# `tests fast <card> on` puts a card on the fast track, in capitals, last,
# and once only, and `off` takes it off, the last one off taking "fast" out
# of the file. Each keeps every profile, "tests" and "archive" as they were.
case_tests_fast_puts_a_card_on_and_takes_it_off() {
  settings_made
  "$E" profile set build effort high >/dev/null || fail "could not set the build's effort to start from"
  "$E" tests queue >/dev/null || fail "could not set the runs to queue to start from"
  local before
  before=$(jq -c '{profiles, tests}' "$(settings)")
  fast_says
  out=$("$E" tests fast lab-548 on) || fail "tests fast lab-548 on exited non-zero: $out"
  case $out in "LAB-548 is on the fast track now."*) ;; *) fail "tests fast lab-548 on did not say LAB-548 is on it: $out" ;; esac
  fast_says LAB-548
  "$E" tests fast ABC-9 on >/dev/null || fail "tests fast ABC-9 on exited non-zero"
  "$E" tests fast LAB-548 on >/dev/null || fail "tests fast LAB-548 on, again, exited non-zero"
  fast_says ABC-9 LAB-548
  [ "$(jq -c '{profiles, tests}' "$(settings)")" = "$before" ] || fail "tests fast on changed the rest: $(cat "$(settings)")"
  out=$("$E" tests fast lab-548 off) || fail "tests fast lab-548 off exited non-zero: $out"
  case $out in "LAB-548 is off the fast track now."*) ;; *) fail "tests fast lab-548 off did not say LAB-548 is off it: $out" ;; esac
  fast_says ABC-9
  "$E" tests fast LAB-548 off >/dev/null || fail "tests fast LAB-548 off, again, exited non-zero"
  fast_says ABC-9
  "$E" tests fast abc-9 off >/dev/null || fail "tests fast abc-9 off exited non-zero"
  fast_says
  [ "$(jq -c '{profiles, tests}' "$(settings)")" = "$before" ] || fail "tests fast off changed the rest: $(cat "$(settings)")"
  "$E" profile ls >/dev/null || fail "profile ls exited non-zero after the changes"
  tests_says queue
}

# What is not a card, or not on or off, is refused, and so is a change made
# from the session of an agent ocnus started, which leaves the file as it
# was. A "fast" that is not a list of card IDs makes the file not valid
# settings.
case_tests_fast_refuses_what_is_not_the_humans() {
  settings_made
  local v body
  for v in lab 548 LAB- '-548' 'LAB 548' 'LAB-5x' '' on; do refuses_tests 'is not a card' fast "$v" on; done
  for v in On yes '' true; do refuses_tests 'is not on or off' fast LAB-548 "$v"; done
  refuses_tests 'usage: ocnus tests fast' fast LAB-548 on now
  refuses_tests 'usage: ocnus tests fast' fast LAB-548
  refuses_tests 'usage: ocnus tests fast' fast --json --json
  export OCNUS_CARD=LAB-547 OCNUS_SPACE=ocnus
  refuses_tests 'only you put a card on the fast track' fast LAB-548 on
  refuses_tests 'only you put a card on the fast track' fast LAB-548 off
  unset OCNUS_CARD OCNUS_SPACE
  export CLAUDE_CODE_AGENT=ocnus-write-up
  refuses_tests 'only you put a card on the fast track' fast LAB-548 on
  unset CLAUDE_CODE_AGENT
  for body in '{"fast":"LAB-548"}' '{"fast":["LAB 548"]}' '{"fast":[548]}' '{"fast":null}' '{"fast":{"LAB-548":true}}'; do
    settings_file "$body"
    if out=$("$E" tests fast 2>&1); then fail "tests fast exited zero with the file '$body': $out"; continue; fi
    case $out in *"$(settings) is not valid settings: its \"fast\" is "*", which is not a list of card IDs like [\"LAB-548\"]"*) ;;
      *) fail "the file '$body' was not refused as not valid settings: $out" ;;
    esac
    refuses_tests 'is not valid settings' fast LAB-548 on
  done
}

# With no file yet, queue makes one, with every profile on the defaults.
case_tests_queue_makes_a_missing_file() {
  "$E" tests queue >/dev/null || fail "tests queue exited non-zero with no file"
  [ "$(jq -c '.tests' "$(settings)" 2>&1)" = '"queue"' ] || fail "the file made does not hold \"tests\": \"queue\": $(cat "$(settings)" 2>&1)"
  [ "$(all_values)" = "$(printf '%s\n' 'build opus xhigh' 'reviewer opus xhigh' 'verifier opus xhigh' 'write-up opus xhigh')" ] ||
    fail "the file made does not name every profile on the defaults: $(cat "$(settings)" 2>&1)"
  tests_says queue
}

# Anything but share or queue, or nothing, is refused, naming both, and the
# file is left as it was.
case_tests_refuses_anything_else() {
  settings_made
  local v
  for v in Share QUEUE one-at-a-time on true '' 'share queue' --share --JSON json; do refuses_tests 'share or queue' "$v"; done
  refuses_tests 'usage: ocnus tests [share|queue|--json]' share queue
  refuses_tests 'usage: ocnus tests [share|queue|--json]' queue --json
  refuses_tests 'usage: ocnus tests [share|queue|--json]' --json queue
  refuses_tests 'usage: ocnus tests [share|queue|--json]' --json --json
  "$E" tests queue >/dev/null
  refuses_tests 'share or queue' yes
  [ "$(jq -c '.tests' "$(settings)")" = '"queue"' ] || fail "a refusal undid the setting: $(cat "$(settings)")"
}

# A "tests" that is not share or queue, or a "tests_hosts" that is not an
# object of a machine's name to an SSH destination, makes the file not
# valid settings: tests, tests --json and status say so, and nothing mends
# it on top.
case_tests_says_a_broken_value() {
  stub_core
  "$E" install >/dev/null
  local body want plain
  while IFS='|' read -r body want; do
    settings_file "$body"
    if out=$("$E" tests 2>&1); then fail "tests exited zero with the file '$body': $out"; continue; fi
    case $out in *"$(settings) is not valid settings: $want"*) ;; *) fail "the file '$body' did not give '$want': $out" ;; esac
    plain=$out
    if out=$("$E" tests --json 2>&1); then fail "tests --json exited zero with the file '$body': $out"; fi
    [ "$out" = "$plain" ] || fail "tests --json did not refuse the file '$body' as tests does: $out"
    if out=$("$E" status 2>&1); then fail "status exited zero with the file '$body'"; fi
    case $out in *"problem    $(settings) is not valid settings: $want"*) ;; *) fail "status did not report '$want': $out" ;; esac
    refuses_tests "$want" queue
  done <<'EOF'
{"tests":"one"}|its "tests" is "one", which is not share or queue
{"tests":"Queue","profiles":{}}|its "tests" is "Queue", which is not share or queue
{"tests":true}|its "tests" is true, which is not share or queue
{"tests":null}|its "tests" is null, which is not share or queue
{"tests_send":"yes"}|its "tests_send" is "yes", which is not true or false
{"tests_send":null}|its "tests_send" is null, which is not true or false
{"tests_hosts":["mac-b"]}|its "tests_hosts" is ["mac-b"], which is not an object of each machine's name to its SSH destination
{"tests_hosts":"mac-b"}|its "tests_hosts" is "mac-b", which is not an object of each machine's name to its SSH destination
{"tests_hosts":{"mac-b":3}}|its "tests_hosts" is {"mac-b":3}, which is not an object of each machine's name to its SSH destination
{"tests_hosts":{"mac b":"me@mac-b"}}|its "tests_hosts" has "mac b": "me@mac-b", which is not a machine's name
{"tests_hosts":{"mac-b":"-oProxyCommand"}}|its "tests_hosts" has "mac-b": "-oProxyCommand", which is not a machine's name
{"tests_hosts":{"mac-b":"me@mac b"}}|its "tests_hosts" has "mac-b": "me@mac b", which is not a machine's name
EOF
  settings_file '{"tests":"queue","archive":true,"profiles":{"build":{"effort":"high"}},"tests_hosts":{"mac-b":"me@mac-b.local","pi_4":"pi"}}'
  "$E" status >/dev/null || fail "status reported a file with \"tests\": \"queue\""
  "$E" profile ls >/dev/null || fail "profile ls refused a file with \"tests\": \"queue\""
  archive_says on
  tests_says queue
  "$E" tests --json | jq -e '.hosts == {"mac-b": "me@mac-b.local", "pi_4": "pi"}' >/dev/null ||
    fail "tests --json did not list the machines in \"tests_hosts\": $("$E" tests --json 2>&1)"
}

# --- the breakdown approval and the rebuild approval -------------------------

# Whether `approval` and its --json form both say the breakdown approval is
# $1 and the rebuild approval is $2, on when it is not given (on or off), the
# JSON naming the settings file. The plain form says the breakdown approval
# first, then the rebuild approval.
approval_says() {
  local breakdown=$1 rebuild=${2:-on} b=false r=false out
  [ "$breakdown" = off ] || b=true
  [ "$rebuild" = off ] || r=true
  out=$("$E" approval 2>&1) || { fail "approval exited non-zero: $out"; return; }
  case $out in "The breakdown approval is $breakdown:"*) ;; *) fail "approval did not say the breakdown approval is $breakdown: $out" ;; esac
  grep -q "^The rebuild approval is $rebuild: " <<<"$out" || fail "approval did not say the rebuild approval is $rebuild: $out"
  out=$("$E" approval --json 2>&1) || { fail "approval --json exited non-zero: $out"; return; }
  [ "$(printf '%s\n' "$out" | grep -c '')" = 1 ] || fail "approval --json is not one line: $out"
  [ "$(printf '%s' "$out" | jq -c --arg f "$(settings)" --argjson b "$b" --argjson r "$r" \
    '.file == $f and .approval == {"breakdown": $b, "rebuild": $r}' 2>&1)" = true ] ||
    fail "approval --json does not say breakdown $b and rebuild $r for $(settings): $out"
}

# Run `approval` with the arguments given, which it must refuse with a
# message holding $1, leaving the settings file byte for byte as it was.
refuses_approval() {
  local want=$1 before out
  shift
  before=$(cksum < "$(settings)")
  if out=$("$E" approval "$@" 2>&1); then fail "approval $* exited zero: $out"; fi
  case $out in *"$want"*) ;; *) fail "approval $* did not say $want: $out" ;; esac
  [ "$(cksum < "$(settings)")" = "$before" ] || fail "approval $* changed the file: $(cat "$(settings)")"
}

# The breakdown approval and the rebuild approval are on with no file, and
# with the file install makes, which has no "approval" in it; update adds
# none either.
case_approval_is_on_by_default() {
  approval_says on
  [ ! -e "$(settings)" ] || fail "approval made the file"
  settings_made
  approval_says on
  jq -e 'has("approval") | not' "$(settings)" >/dev/null || fail "install wrote \"approval\": $(cat "$(settings)")"
  "$E" update --no-pull >/dev/null || fail "update exited non-zero"
  approval_says on
  jq -e 'has("approval") | not' "$(settings)" >/dev/null || fail "update wrote \"approval\": $(cat "$(settings)")"
}

# --breakdown off and on set "approval" in the file, and the profiles,
# "archive" and "tests" stay as they were.
case_approval_off_and_on_keep_the_rest() {
  settings_made
  "$E" profile set build effort high >/dev/null || fail "could not set the build's effort to start from"
  "$E" linear archive on >/dev/null || fail "could not turn archiving on to start from"
  "$E" tests queue >/dev/null || fail "could not have the test runs queue to start from"
  local before
  before=$(jq -c '{profiles, archive, tests}' "$(settings)")
  out=$("$E" approval --breakdown off) || fail "approval --breakdown off exited non-zero: $out"
  case $out in "The breakdown approval is off now."*) ;; *) fail "approval --breakdown off did not say it is off: $out" ;; esac
  [ "$(jq -c '.approval' "$(settings)")" = '{"breakdown":false}' ] ||
    fail "the file does not hold \"approval\": {\"breakdown\": false}: $(cat "$(settings)")"
  [ "$(jq -c '{profiles, archive, tests}' "$(settings)")" = "$before" ] || fail "approval --breakdown off changed the rest: $(cat "$(settings)")"
  approval_says off
  out=$("$E" approval --breakdown on) || fail "approval --breakdown on exited non-zero: $out"
  case $out in "The breakdown approval is on now."*) ;; *) fail "approval --breakdown on did not say it is on: $out" ;; esac
  [ "$(jq -c '.approval' "$(settings)")" = '{"breakdown":true}' ] ||
    fail "the file does not hold \"approval\": {\"breakdown\": true}: $(cat "$(settings)")"
  [ "$(jq -c '{profiles, archive, tests}' "$(settings)")" = "$before" ] || fail "approval --breakdown on changed the rest: $(cat "$(settings)")"
  approval_says on
  "$E" profile ls >/dev/null || fail "profile ls exited non-zero after the changes"
  archive_says on
  tests_says queue
}

# --rebuild off and on set "rebuild" beside "breakdown" in the file's
# "approval", and the profiles, "archive", "tests" and the breakdown approval
# stay as they were. Each says what it set.
case_rebuild_off_and_on_keep_the_rest() {
  settings_made
  "$E" profile set build effort high >/dev/null || fail "could not set the build's effort to start from"
  "$E" linear archive on >/dev/null || fail "could not turn archiving on to start from"
  "$E" tests queue >/dev/null || fail "could not have the test runs queue to start from"
  "$E" approval --breakdown off >/dev/null || fail "could not turn the breakdown approval off to start from"
  local before
  before=$(jq -c '{profiles, archive, tests}' "$(settings)")
  out=$("$E" approval --rebuild off) || fail "approval --rebuild off exited non-zero: $out"
  case $out in "The rebuild approval is off now."*) ;; *) fail "approval --rebuild off did not say it is off: $out" ;; esac
  [ "$(jq -c '.approval' "$(settings)")" = '{"breakdown":false,"rebuild":false}' ] ||
    fail "the file does not hold \"rebuild\": false beside \"breakdown\": false: $(cat "$(settings)")"
  [ "$(jq -c '{profiles, archive, tests}' "$(settings)")" = "$before" ] || fail "approval --rebuild off changed the rest: $(cat "$(settings)")"
  approval_says off off
  out=$("$E" approval --rebuild on) || fail "approval --rebuild on exited non-zero: $out"
  case $out in "The rebuild approval is on now."*) ;; *) fail "approval --rebuild on did not say it is on: $out" ;; esac
  [ "$(jq -c '.approval' "$(settings)")" = '{"breakdown":false,"rebuild":true}' ] ||
    fail "the file does not hold \"rebuild\": true beside \"breakdown\": false: $(cat "$(settings)")"
  [ "$(jq -c '{profiles, archive, tests}' "$(settings)")" = "$before" ] || fail "approval --rebuild on changed the rest: $(cat "$(settings)")"
  approval_says off on
  # Turning the breakdown approval on leaves the rebuild approval as it is.
  "$E" approval --rebuild off >/dev/null || fail "could not turn the rebuild approval off again"
  "$E" approval --breakdown on >/dev/null || fail "could not turn the breakdown approval on"
  [ "$(jq -c '.approval' "$(settings)")" = '{"breakdown":true,"rebuild":false}' ] ||
    fail "approval --breakdown on changed the rebuild approval: $(cat "$(settings)")"
  approval_says on off
  "$E" profile ls >/dev/null || fail "profile ls exited non-zero after the changes"
  archive_says on
  tests_says queue
}

# With no file yet, turning it off makes one, with every profile on the
# defaults.
case_approval_off_makes_a_missing_file() {
  "$E" approval --breakdown off >/dev/null || fail "approval --breakdown off exited non-zero with no file"
  [ "$(jq -c '.approval' "$(settings)" 2>&1)" = '{"breakdown":false}' ] ||
    fail "the file made does not hold \"approval\": {\"breakdown\": false}: $(cat "$(settings)" 2>&1)"
  [ "$(all_values)" = "$(printf '%s\n' 'build opus xhigh' 'reviewer opus xhigh' 'verifier opus xhigh' 'write-up opus xhigh')" ] ||
    fail "the file made does not name every profile on the defaults: $(cat "$(settings)" 2>&1)"
  approval_says off
  # Turning the rebuild approval off makes the same file, but for its
  # approval: every profile on the defaults, as checked just above.
  local defaults
  defaults=$(all_values)
  rm -f "$(settings)"
  "$E" approval --rebuild off >/dev/null || fail "approval --rebuild off exited non-zero with no file"
  [ "$(jq -c '.approval' "$(settings)" 2>&1)" = '{"rebuild":false}' ] ||
    fail "the file made does not hold \"approval\": {\"rebuild\": false}: $(cat "$(settings)" 2>&1)"
  [ "$(all_values)" = "$defaults" ] ||
    fail "the file made does not name every profile on the defaults: $(cat "$(settings)" 2>&1)"
  approval_says on off
}

# Anything but --breakdown on or off, --rebuild on or off, --json or nothing
# is refused, naming what it takes, and the file is left as it was.
case_approval_refuses_anything_else() {
  settings_made
  local takes='--breakdown on or --breakdown off, --rebuild on or --rebuild off, or nothing'
  local v
  for v in On ON yes true 1 Off '' 'on off' maybe; do
    refuses_approval "$takes" --breakdown "$v"
    refuses_approval "$takes" --rebuild "$v"
  done
  for v in on off yes --breakdown --rebuild --on --Breakdown --Rebuild --plan --define nonsense ''; do refuses_approval "$takes" "$v"; done
  refuses_approval "$takes" --plan on
  refuses_approval "$takes" --plan off
  refuses_approval "$takes" on --breakdown
  refuses_approval "$takes" on --rebuild
  refuses_approval "$takes" --json --breakdown
  refuses_approval "$takes" --json --rebuild
  refuses_approval "$takes" --breakdown off --json
  refuses_approval "$takes" --json --breakdown off
  refuses_approval "$takes" --rebuild off --json
  refuses_approval "$takes" --json --rebuild off
  refuses_approval "$takes" --breakdown off --plan on
  refuses_approval "$takes" --breakdown off --rebuild off
  refuses_approval "$takes" --rebuild off --breakdown off
  refuses_approval "$takes" --breakdown off extra
  refuses_approval "$takes" --rebuild off extra
  "$E" approval --breakdown off >/dev/null
  "$E" approval --rebuild off >/dev/null
  refuses_approval "$takes" --breakdown yes
  refuses_approval "$takes" --rebuild maybe
  [ "$(jq -c '.approval' "$(settings)")" = '{"breakdown":false,"rebuild":false}' ] || fail "a refusal undid the settings: $(cat "$(settings)")"
}

# An "approval" that is not an object, names an approval other than
# breakdown and rebuild, or holds anything but true or false makes the file
# not valid settings: approval, its --json form and status say so, and
# nothing mends it on top.
case_approval_says_a_broken_value() {
  stub_core
  "$E" install >/dev/null
  local body want
  while IFS='|' read -r body want; do
    settings_file "$body"
    if out=$("$E" approval 2>&1); then fail "approval exited zero with the file '$body': $out"; continue; fi
    case $out in *"$(settings) is not valid settings: $want"*) ;; *) fail "the file '$body' did not give '$want': $out" ;; esac
    if out=$("$E" approval --json 2>&1); then fail "approval --json exited zero with the file '$body': $out"; fi
    case $out in *"$(settings) is not valid settings: $want"*) ;; *) fail "approval --json with the file '$body' did not give '$want': $out" ;; esac
    if out=$("$E" status 2>&1); then fail "status exited zero with the file '$body'"; fi
    case $out in *"problem    $(settings) is not valid settings: $want"*) ;; *) fail "status did not report '$want': $out" ;; esac
    refuses_approval "$want" --breakdown off
    refuses_approval "$want" --rebuild off
  done <<'EOF'
{"approval":"off"}|its "approval" is "off", which is not an object like {"breakdown":false}
{"approval":false,"profiles":{}}|its "approval" is false, which is not an object like {"breakdown":false}
{"approval":null}|its "approval" is null, which is not an object like {"breakdown":false}
{"approval":["breakdown"]}|its "approval" is ["breakdown"], which is not an object like {"breakdown":false}
{"approval":{"plan":false}}|its "approval" names "plan", which is not an approval: breakdown and rebuild are the only ones
{"approval":{"breakdown":false,"Breakdown":true}}|its "approval" names "Breakdown", which is not an approval: breakdown and rebuild are the only ones
{"approval":{"rebuild":false,"Rebuild":true}}|its "approval" names "Rebuild", which is not an approval: breakdown and rebuild are the only ones
{"approval":{"breakdown":"off"}}|its "approval" has "breakdown": "off", which is not true or false
{"approval":{"breakdown":0}}|its "approval" has "breakdown": 0, which is not true or false
{"approval":{"breakdown":null}}|its "approval" has "breakdown": null, which is not true or false
{"approval":{"rebuild":"off"}}|its "approval" has "rebuild": "off", which is not true or false
{"approval":{"breakdown":false,"rebuild":1}}|its "approval" has "rebuild": 1, which is not true or false
{"approval":{"rebuild":null}}|its "approval" has "rebuild": null, which is not true or false
EOF
  settings_file '{"approval":{},"profiles":{}}'
  approval_says on on
  settings_file '{"approval":{"breakdown":false},"tests":"queue","archive":true,"profiles":{"build":{"effort":"high"}}}'
  "$E" status >/dev/null || fail "status reported a file with \"approval\": {\"breakdown\": false}"
  "$E" profile ls >/dev/null || fail "profile ls refused a file with \"approval\": {\"breakdown\": false}"
  archive_says on
  tests_says queue
  approval_says off on
  settings_file '{"approval":{"rebuild":false},"profiles":{}}'
  "$E" status >/dev/null || fail "status reported a file with \"approval\": {\"rebuild\": false}"
  approval_says on off
}

# --- billing ----------------------------------------------------------------

# An Anthropic API key for tests, and another one. No test reaches Anthropic.
ANTHROPIC_KEY=sk-ant-api03-Test0123456789_abc-DEF
OTHER_ANTHROPIC_KEY=sk-ant-api03-Exported9876543210

# The Anthropic key the env file holds, or nothing.
anthropic_key_in_file() { sed -n 's/^ANTHROPIC_API_KEY=//p' "$(env_file)" 2>/dev/null; }

# Whether `billing` and its --json form both say every agent runs on $1
# (subscription or api), and the JSON that a key is saved, $2 (true or
# false), naming the settings file.
billing_says() {
  local want=$1 key=${2:-false} said='the API' out
  [ "$want" = api ] || said='the subscription'
  out=$("$E" billing 2>&1) || { fail "billing exited non-zero: $out"; return; }
  case $out in "Billing is on $said:"*) ;; *) fail "billing did not say it is on $said: $out" ;; esac
  case $out in *"$ANTHROPIC_KEY"*) fail "billing printed the key: $out" ;; esac
  out=$("$E" billing --json 2>&1) || { fail "billing --json exited non-zero: $out"; return; }
  [ "$(printf '%s\n' "$out" | grep -c '')" = 1 ] || fail "billing --json is not one line: $out"
  printf '%s' "$out" | jq -e --arg f "$(settings)" --arg v "$want" --argjson key "$key" \
    '.file == $f and .billing == $v and .key == $key and length == 3' >/dev/null ||
    fail "billing --json does not say $want with key $key for $(settings): $out"
}

# Run `billing` with the arguments given, which it must refuse with a message
# holding $1, leaving the settings file byte for byte as it was.
refuses_billing() {
  local want=$1 before out
  shift
  before=$(cksum < "$(settings)")
  if out=$("$E" billing "$@" 2>&1); then fail "billing $* exited zero: $out"; fi
  case $out in *"$want"*) ;; *) fail "billing $* did not say $want: $out" ;; esac
  [ "$(cksum < "$(settings)")" = "$before" ] || fail "billing $* changed the file: $(cat "$(settings)")"
}

# The key is read from stdin, and saved as one line of the env file, which
# keeps its other lines, an older key's line going, and is readable by its
# owner alone. It is never printed.
case_billing_key_saves_the_key() {
  mkdir -p "$HOME/.config/ocnus"
  printf '%s\n' '# mine' "LINEAR_API_KEY=$KEY" 'ANTHROPIC_API_KEY=sk-ant-old' 'OCNUS_HARNESS=codex' > "$(env_file)"
  chmod 644 "$(env_file)"
  out=$(printf '%s\n' "$ANTHROPIC_KEY" | "$E" billing key 2>&1) || fail "billing key exited non-zero: $out"
  case $out in *"$ANTHROPIC_KEY"*) fail "printed the key: $out" ;; esac
  case $out in *"$(env_file)"*) ;; *) fail "did not say where the key was saved: $out" ;; esac
  want=$(printf '%s\n' '# mine' "LINEAR_API_KEY=$KEY" 'OCNUS_HARNESS=codex' "ANTHROPIC_API_KEY=$ANTHROPIC_KEY")
  [ "$(cat "$(env_file)" 2>&1)" = "$want" ] || fail "the env file holds: $(cat "$(env_file)" 2>&1)"
  case $(ls -l "$(env_file)" 2>&1) in
    -rw-------*) ;;
    *) fail "others can read the env file: $(ls -l "$(env_file)" 2>&1)" ;;
  esac
  # With no file yet, it makes one, holding the key alone.
  rm -f "$(env_file)"
  printf '%s\n' "$ANTHROPIC_KEY" | "$E" billing key >/dev/null 2>&1 || fail "billing key exited non-zero with no env file"
  [ "$(cat "$(env_file)" 2>&1)" = "ANTHROPIC_API_KEY=$ANTHROPIC_KEY" ] || fail "the env file made holds: $(cat "$(env_file)" 2>&1)"
  case $(ls -l "$(env_file)" 2>&1) in
    -rw-------*) ;;
    *) fail "others can read the env file made: $(ls -l "$(env_file)" 2>&1)" ;;
  esac
  billing_says subscription true
}

# The key is never an argument, where the shell's history and ps would show
# it: an argument after key is refused, without being printed, and nothing is
# saved.
case_billing_key_refuses_an_argument() {
  local args
  for args in "$ANTHROPIC_KEY" "--print $ANTHROPIC_KEY" "$ANTHROPIC_KEY --print" '--json'; do
    # shellcheck disable=SC2086
    out=$(printf '%s\n' "$ANTHROPIC_KEY" | "$E" billing key $args 2>&1) && fail "billing key $args exited zero"
    case $out in *'it asks for the key, or reads it from stdin; the key is never an argument'*) ;; *) fail "billing key $args did not say how the key is given: $out" ;; esac
    case $out in *"$ANTHROPIC_KEY"*) fail "printed the key: $out" ;; esac
  done
  [ ! -e "$(env_file)" ] || fail "saved something: $(cat "$(env_file)")"
}

# Only an Anthropic API key is saved: sk-ant- and then letters, digits, - and
# _. Anything else is refused, and the file is left as it was.
case_billing_key_refuses_what_is_not_a_key() {
  local k before
  mkdir -p "$HOME/.config/ocnus"
  printf '%s\n' "ANTHROPIC_API_KEY=$ANTHROPIC_KEY" > "$(env_file)"
  before=$(cksum < "$(env_file)")
  for k in '' '   ' 'sk-ant-' "$KEY" 'sk-proj-abc' 'two words' 'sk-ant-two words' 'sk-ant-quote"d' "sk-ant-it's" \
      'sk-ant-back\slash' 'sk-ant-a#b' 'sk-ant-a=b' 'SK-ANT-abc'; do
    out=$(printf '%s\n' "$k" | "$E" billing key 2>&1) && fail "accepted the key '$k'"
    case $out in *'not an Anthropic API key'* | *'no key was given'*) ;; *) fail "did not say '$k' is not a key: $out" ;; esac
  done
  [ "$(cksum < "$(env_file)")" = "$before" ] || fail "changed the env file: $(cat "$(env_file)")"
  # A key pasted with spaces or a line ending around it is the key.
  printf '  %s \r\n' "$ANTHROPIC_KEY" | "$E" billing key >/dev/null 2>&1 || fail "refused a key with spaces around it"
  [ "$(anthropic_key_in_file)" = "$ANTHROPIC_KEY" ] || fail "the env file holds: $(cat -v "$(env_file)")"
}

# A linked env file is left alone, as `linear key` leaves it, before the key
# is asked for.
case_billing_key_leaves_a_linked_env_file_alone() {
  mkdir -p "$HOME/.config/ocnus" "$TMP/dotfiles"
  echo 'OCNUS_HARNESS=codex' > "$TMP/dotfiles/env"
  ln -s "$TMP/dotfiles/env" "$(env_file)"
  out=$(printf '%s\n' "$ANTHROPIC_KEY" | "$E" billing key 2>&1) && fail "exited zero for a linked env file"
  is_link_to "$(env_file)" "$TMP/dotfiles/env" || fail "the link was replaced"
  [ "$(cat "$TMP/dotfiles/env")" = 'OCNUS_HARNESS=codex' ] ||
    fail "the file it links to holds: $(cat "$TMP/dotfiles/env")"
  case $out in *"is a link"*"ANTHROPIC_API_KEY=<your key>"*) ;; *) fail "did not say the env file is a link, and the line to add: $out" ;; esac
  case $out in *"$ANTHROPIC_KEY"*) fail "printed the key: $out" ;; esac
}

# Every agent runs on the subscription with no file, and with the file
# install makes, which has no "billing" in it; update adds none either.
case_billing_is_subscription_by_default() {
  billing_says subscription
  [ ! -e "$(settings)" ] || fail "billing made the file"
  settings_made
  billing_says subscription
  jq -e 'has("billing") | not' "$(settings)" >/dev/null || fail "install wrote \"billing\": $(cat "$(settings)")"
  "$E" update --no-pull >/dev/null || fail "update exited non-zero"
  billing_says subscription
  jq -e 'has("billing") | not' "$(settings)" >/dev/null || fail "update wrote \"billing\": $(cat "$(settings)")"
}

# api and subscription set "billing" in the file, and the profiles,
# "archive", "tests" and "approval" stay as they were. api with no key saved
# says that task new and task build stop until one is.
case_billing_api_and_subscription_keep_the_rest() {
  settings_made
  "$E" profile set build effort high >/dev/null || fail "could not set the build's effort to start from"
  "$E" linear archive on >/dev/null || fail "could not turn archiving on to start from"
  "$E" tests queue >/dev/null || fail "could not have the test runs queue to start from"
  "$E" approval --breakdown off >/dev/null || fail "could not turn the breakdown approval off to start from"
  local before
  before=$(jq -c '{profiles, archive, tests, approval}' "$(settings)")
  out=$("$E" billing api) || fail "billing api exited non-zero: $out"
  case $out in "Billing is on the API now."*) ;; *) fail "billing api did not say it is on the API: $out" ;; esac
  case $out in *"ocnus billing key"*) ;; *) fail "billing api did not say how to save the key it needs: $out" ;; esac
  [ "$(jq -c '.billing' "$(settings)")" = '"api"' ] || fail "the file does not hold \"billing\": \"api\": $(cat "$(settings)")"
  [ "$(jq -c '{profiles, archive, tests, approval}' "$(settings)")" = "$before" ] || fail "billing api changed the rest: $(cat "$(settings)")"
  billing_says api
  out=$("$E" billing subscription) || fail "billing subscription exited non-zero: $out"
  case $out in "Billing is on the subscription now."*) ;; *) fail "billing subscription did not say it is on the subscription: $out" ;; esac
  [ "$(jq -c '.billing' "$(settings)")" = '"subscription"' ] || fail "the file does not hold \"billing\": \"subscription\": $(cat "$(settings)")"
  [ "$(jq -c '{profiles, archive, tests, approval}' "$(settings)")" = "$before" ] || fail "billing subscription changed the rest: $(cat "$(settings)")"
  billing_says subscription
  # With a key saved, api does not ask for one.
  printf '%s\n' "$ANTHROPIC_KEY" | "$E" billing key >/dev/null || fail "could not save a key"
  out=$("$E" billing api) || fail "billing api exited non-zero with a key saved: $out"
  case $out in *"ocnus billing key"*) fail "billing api asked for a key with one saved: $out" ;; esac
  case $out in *"$ANTHROPIC_KEY"*) fail "billing api printed the key: $out" ;; esac
  billing_says api true
  "$E" profile ls >/dev/null || fail "profile ls exited non-zero after the changes"
  archive_says on
  tests_says queue
  approval_says off
}

# With no file yet, api makes one, with every profile on the defaults.
case_billing_api_makes_a_missing_file() {
  "$E" billing api >/dev/null || fail "billing api exited non-zero with no file"
  [ "$(jq -c '.billing' "$(settings)" 2>&1)" = '"api"' ] || fail "the file made does not hold \"billing\": \"api\": $(cat "$(settings)" 2>&1)"
  [ "$(all_values)" = "$(printf '%s\n' 'build opus xhigh' 'reviewer opus xhigh' 'verifier opus xhigh' 'write-up opus xhigh')" ] ||
    fail "the file made does not name every profile on the defaults: $(cat "$(settings)" 2>&1)"
  billing_says api
}

# Anything but api, subscription, key or --json, or nothing, is refused,
# naming what it takes, and the file is left as it was.
case_billing_refuses_anything_else() {
  settings_made
  local takes='api or subscription' v
  for v in API Api Subscription sub claude console on off true '' --api --JSON json 'api subscription'; do refuses_billing "$takes" "$v"; done
  refuses_billing 'usage: ocnus billing' api subscription
  refuses_billing 'usage: ocnus billing' api --json
  refuses_billing 'usage: ocnus billing' --json api
  refuses_billing 'usage: ocnus billing' --json --json
  refuses_billing 'usage: ocnus billing' subscription extra
  "$E" billing api >/dev/null
  refuses_billing "$takes" yes
  [ "$(jq -c '.billing' "$(settings)")" = '"api"' ] || fail "a refusal undid the setting: $(cat "$(settings)")"
}

# A "billing" that is not subscription or api makes the file not valid
# settings: billing, billing --json and status say so, and nothing mends it
# on top.
case_billing_says_a_broken_value() {
  stub_core
  "$E" install >/dev/null
  local body want plain
  while IFS='|' read -r body want; do
    settings_file "$body"
    if out=$("$E" billing 2>&1); then fail "billing exited zero with the file '$body': $out"; continue; fi
    case $out in *"$(settings) is not valid settings: $want"*) ;; *) fail "the file '$body' did not give '$want': $out" ;; esac
    plain=$out
    if out=$("$E" billing --json 2>&1); then fail "billing --json exited zero with the file '$body': $out"; fi
    [ "$out" = "$plain" ] || fail "billing --json did not refuse the file '$body' as billing does: $out"
    if out=$("$E" status 2>&1); then fail "status exited zero with the file '$body'"; fi
    case $out in *"problem    $(settings) is not valid settings: $want"*) ;; *) fail "status did not report '$want': $out" ;; esac
    refuses_billing "$want" api
  done <<'EOF'
{"billing":"API"}|its "billing" is "API", which is not subscription or api
{"billing":"console","profiles":{}}|its "billing" is "console", which is not subscription or api
{"billing":true}|its "billing" is true, which is not subscription or api
{"billing":null}|its "billing" is null, which is not subscription or api
{"billing":{"mode":"api"}}|its "billing" is {"mode":"api"}, which is not subscription or api
EOF
  # A file with "billing": "api" is valid settings. With a key saved, since
  # status lists api with none saved as a problem of its own.
  settings_file '{"billing":"api","approval":{"breakdown":false},"tests":"queue","archive":true,"profiles":{"build":{"effort":"high"}}}'
  printf '%s\n' "$ANTHROPIC_KEY" | "$E" billing key >/dev/null 2>&1 || fail "could not save a key"
  "$E" status >/dev/null || fail "status reported a file with \"billing\": \"api\""
  "$E" profile ls >/dev/null || fail "profile ls refused a file with \"billing\": \"api\""
  archive_says on
  tests_says queue
  approval_says off
  billing_says api true
}

# `billing key --print` is what claude's apiKeyHelper runs: it prints the
# saved key, whatever billing is set to now, so that an agent started on the
# API keeps it after a switch. A key exported in the shell never takes the
# saved one's place. With no key saved, it fails, printing nothing.
case_billing_key_print_ignores_the_mode() {
  settings_made
  out=$("$E" billing key --print 2>"$TMP/err") && fail "billing key --print exited zero with no key saved: $out"
  [ -z "$out" ] || fail "billing key --print printed something with no key saved: $out"
  grep -qF 'ocnus billing key' "$TMP/err" || fail "did not say how to save a key: $(cat "$TMP/err")"
  printf '%s\n' "$ANTHROPIC_KEY" | "$E" billing key >/dev/null || fail "could not save a key"
  local mode
  for mode in api subscription; do
    "$E" billing "$mode" >/dev/null || fail "billing $mode exited non-zero"
    out=$("$E" billing key --print 2>&1) || fail "billing key --print exited non-zero on $mode: $out"
    [ "$out" = "$ANTHROPIC_KEY" ] || fail "billing key --print on $mode printed: $out"
    out=$(ANTHROPIC_API_KEY=$OTHER_ANTHROPIC_KEY "$E" billing key --print 2>&1) || fail "billing key --print exited non-zero with a key exported"
    [ "$out" = "$ANTHROPIC_KEY" ] || fail "billing key --print printed the exported key, not the saved one: $out"
  done
  # Nor does an exported key count as saved when none is.
  rm -f "$(env_file)"
  out=$(ANTHROPIC_API_KEY=$OTHER_ANTHROPIC_KEY "$E" billing key --print 2>/dev/null) &&
    fail "billing key --print took the exported key as saved: $out"
  [ -z "$out" ] || fail "billing key --print printed the exported key: $out"
  out=$(ANTHROPIC_API_KEY=$OTHER_ANTHROPIC_KEY "$E" billing --json 2>&1)
  printf '%s' "$out" | jq -e '.key == false' >/dev/null || fail "billing --json took the exported key as saved: $out"
}

# --- the chain --------------------------------------------------------------

# Whether `ocnus chain` and its --json form both say the chain is $1 (on or
# off), the JSON naming the settings file.
chain_says() {
  local want=$1 json=false out
  [ "$want" = off ] || json=true
  out=$("$E" chain 2>&1) || { fail "chain exited non-zero: $out"; return; }
  case $out in "The chain is $want:"*) ;; *) fail "chain did not say the chain is $want: $out" ;; esac
  out=$("$E" chain --json 2>&1) || { fail "chain --json exited non-zero: $out"; return; }
  [ "$(printf '%s\n' "$out" | grep -c '')" = 1 ] || fail "chain --json is not one line: $out"
  printf '%s' "$out" | jq -e --arg f "$(settings)" --argjson on "$json" '.file == $f and .chain == $on' >/dev/null ||
    fail "chain --json does not say $json for $(settings): $out"
}

# Run `chain` with the arguments given, which it must refuse with a message
# holding $1, leaving the settings file byte for byte as it was.
refuses_chain() {
  local want=$1 before out
  shift
  before=$(cksum < "$(settings)")
  if out=$("$E" chain "$@" 2>&1); then fail "chain $* exited zero: $out"; fi
  case $out in *"$want"*) ;; *) fail "chain $* did not say $want: $out" ;; esac
  [ "$(cksum < "$(settings)")" = "$before" ] || fail "chain $* changed the file: $(cat "$(settings)")"
}

# The chain is on with no file, and with the file install makes, which has no
# "chain" in it; update adds none either. Before this change there was no
# chain, and `ocnus chain` printed the help.
case_chain_is_on_by_default() {
  chain_says on
  [ ! -e "$(settings)" ] || fail "chain made the file"
  settings_made
  chain_says on
  jq -e 'has("chain") | not' "$(settings)" >/dev/null || fail "install wrote \"chain\": $(cat "$(settings)")"
  "$E" update --no-pull >/dev/null || fail "update exited non-zero"
  chain_says on
  jq -e 'has("chain") | not' "$(settings)" >/dev/null || fail "update wrote \"chain\": $(cat "$(settings)")"
  case $("$E" help 2>&1) in
    *'ocnus chain [on|off|--json]'*) ;;
    *) fail "the help does not name ocnus chain" ;;
  esac
}

# off and on set "chain" in the file, and say what the watch does now, and
# every other setting stays as it was.
case_chain_off_and_on_keep_the_rest() {
  settings_made
  "$E" profile set build effort high >/dev/null || fail "could not set the build's effort to start from"
  "$E" linear archive on >/dev/null || fail "could not turn archiving on to start from"
  "$E" tests queue >/dev/null || fail "could not have the test runs queue to start from"
  "$E" approval --breakdown off >/dev/null || fail "could not turn the breakdown approval off to start from"
  local before
  before=$(jq -c '{profiles, archive, tests, approval}' "$(settings)")
  out=$("$E" chain off) || fail "chain off exited non-zero: $out"
  case $out in "The chain is off now. ocnus's watch starts no card"*) ;; *) fail "chain off did not say the chain is off: $out" ;; esac
  [ "$(jq -c '.chain' "$(settings)")" = false ] || fail "the file does not hold \"chain\": false: $(cat "$(settings)")"
  [ "$(jq -c '{profiles, archive, tests, approval}' "$(settings)")" = "$before" ] || fail "chain off changed the rest: $(cat "$(settings)")"
  chain_says off
  case $("$E" chain) in *'ocnus task ready <space>'*'Turn it on with: ocnus chain on'*) ;; *) fail "chain, off, does not say how to start the ready cards and how to turn it on: $("$E" chain)" ;; esac
  out=$("$E" chain on) || fail "chain on exited non-zero: $out"
  case $out in "The chain is on now."*) ;; *) fail "chain on did not say the chain is on: $out" ;; esac
  [ "$(jq -c '.chain' "$(settings)")" = true ] || fail "the file does not hold \"chain\": true: $(cat "$(settings)")"
  [ "$(jq -c '{profiles, archive, tests, approval}' "$(settings)")" = "$before" ] || fail "chain on changed the rest: $(cat "$(settings)")"
  chain_says on
  case $("$E" chain) in *'Turn it off with: ocnus chain off'*) ;; *) fail "chain, on, does not say how to turn it off: $("$E" chain)" ;; esac
  "$E" profile ls >/dev/null || fail "profile ls exited non-zero after the changes"
  archive_says on
  tests_says queue
  approval_says off
}

# With no file yet, turning it off makes one, with every profile on the
# defaults.
case_chain_off_makes_a_missing_file() {
  "$E" chain off >/dev/null || fail "chain off exited non-zero with no file"
  [ "$(jq -c '.chain' "$(settings)" 2>&1)" = false ] || fail "the file made does not hold \"chain\": false: $(cat "$(settings)" 2>&1)"
  [ "$(all_values)" = "$(printf '%s\n' 'build opus xhigh' 'reviewer opus xhigh' 'verifier opus xhigh' 'write-up opus xhigh')" ] ||
    fail "the file made does not name every profile on the defaults: $(cat "$(settings)" 2>&1)"
  chain_says off
}

# Anything but on or off, or nothing, is refused, and the file is left as it
# was.
case_chain_refuses_anything_else() {
  settings_made
  local v
  for v in yes true ON On 1 false '' 'on off' --on --off; do refuses_chain 'on or off' "$v"; done
  refuses_chain 'usage: ocnus chain' on --json
  refuses_chain 'usage: ocnus chain' --json off
  refuses_chain 'usage: ocnus chain' on off
  "$E" chain off >/dev/null
  refuses_chain 'on or off' yes
  [ "$(jq -c '.chain' "$(settings)")" = false ] || fail "a refusal undid the setting: $(cat "$(settings)")"
}

# A "chain" that is not true or false makes the file not valid settings:
# chain and status say so, and nothing mends it on top.
case_chain_says_a_broken_value() {
  stub_core
  "$E" install >/dev/null
  local body want
  while IFS='|' read -r body want; do
    settings_file "$body"
    if out=$("$E" chain 2>&1); then fail "chain exited zero with the file '$body': $out"; continue; fi
    case $out in *"$(settings) is not valid settings: $want"*) ;; *) fail "the file '$body' did not give '$want': $out" ;; esac
    if out=$("$E" chain --json 2>&1); then fail "chain --json exited zero with the file '$body': $out"; fi
    if out=$("$E" status 2>&1); then fail "status exited zero with the file '$body'"; fi
    case $out in *"problem    $(settings) is not valid settings: $want"*) ;; *) fail "status did not report '$want': $out" ;; esac
    refuses_chain "$want" off
  done <<'EOF'
{"chain":"off"}|its "chain" is "off", which is not true or false
{"chain":0,"profiles":{}}|its "chain" is 0, which is not true or false
{"chain":null}|its "chain" is null, which is not true or false
{"chain":{"on":false}}|its "chain" is {"on":false}, which is not true or false
EOF
  settings_file '{"chain":false,"archive":true,"tests":"queue","profiles":{"build":{"effort":"high"}}}'
  "$E" status >/dev/null || fail "status reported a file with \"chain\": false"
  "$E" profile ls >/dev/null || fail "profile ls refused a file with \"chain\": false"
  archive_says on
  tests_says queue
  chain_says off
}

# --- stacking ---------------------------------------------------------------

# Whether `ocnus stack` and its --json form both say stacking is $1 (on or
# off), the JSON naming the settings file.
stack_says() {
  local want=$1 json=false out
  [ "$want" = off ] || json=true
  out=$("$E" stack 2>&1) || { fail "stack exited non-zero: $out"; return; }
  case $out in "Stacking is $want:"*) ;; *) fail "stack did not say stacking is $want: $out" ;; esac
  out=$("$E" stack --json 2>&1) || { fail "stack --json exited non-zero: $out"; return; }
  [ "$(printf '%s\n' "$out" | grep -c '')" = 1 ] || fail "stack --json is not one line: $out"
  printf '%s' "$out" | jq -e --arg f "$(settings)" --argjson on "$json" '.file == $f and .stack == $on' >/dev/null ||
    fail "stack --json does not say $json for $(settings): $out"
}

# Run `stack` with the arguments given, which it must refuse with a message
# holding $1, leaving the settings file byte for byte as it was.
refuses_stack() {
  local want=$1 before out
  shift
  before=$(cksum < "$(settings)")
  if out=$("$E" stack "$@" 2>&1); then fail "stack $* exited zero: $out"; fi
  case $out in *"$want"*) ;; *) fail "stack $* did not say $want: $out" ;; esac
  [ "$(cksum < "$(settings)")" = "$before" ] || fail "stack $* changed the file: $(cat "$(settings)")"
}

# Stacking is off with no file, and with the file install makes, which has
# no "stack" in it; update adds none either. Before this change there was no
# stacking, and `ocnus stack` printed the help.
case_stack_is_off_by_default() {
  stack_says off
  [ ! -e "$(settings)" ] || fail "stack made the file"
  settings_made
  stack_says off
  jq -e 'has("stack") | not' "$(settings)" >/dev/null || fail "install wrote \"stack\": $(cat "$(settings)")"
  "$E" update --no-pull >/dev/null || fail "update exited non-zero"
  stack_says off
  jq -e 'has("stack") | not' "$(settings)" >/dev/null || fail "update wrote \"stack\": $(cat "$(settings)")"
  case $("$E" help 2>&1) in
    *'ocnus stack [on|off|--json]'*) ;;
    *) fail "the help does not name ocnus stack" ;;
  esac
}

# on and off set "stack" in the file, and say what a slice does now, and
# every other setting stays as it was.
case_stack_on_and_off_keep_the_rest() {
  settings_made
  "$E" profile set build effort high >/dev/null || fail "could not set the build's effort to start from"
  "$E" linear archive on >/dev/null || fail "could not turn archiving on to start from"
  "$E" tests queue >/dev/null || fail "could not have the test runs queue to start from"
  "$E" approval --breakdown off >/dev/null || fail "could not turn the breakdown approval off to start from"
  "$E" chain off >/dev/null || fail "could not turn the chain off to start from"
  local before
  before=$(jq -c '{profiles, archive, tests, approval, chain}' "$(settings)")
  out=$("$E" stack on) || fail "stack on exited non-zero: $out"
  case $out in "Stacking is on now. Once a slice's review step hands on to its pull request"*) ;; *) fail "stack on did not say stacking is on: $out" ;; esac
  [ "$(jq -c '.stack' "$(settings)")" = true ] || fail "the file does not hold \"stack\": true: $(cat "$(settings)")"
  [ "$(jq -c '{profiles, archive, tests, approval, chain}' "$(settings)")" = "$before" ] || fail "stack on changed the rest: $(cat "$(settings)")"
  stack_says on
  case $("$E" stack) in *'Turn it off with: ocnus stack off'*) ;; *) fail "stack, on, does not say how to turn it off: $("$E" stack)" ;; esac
  out=$("$E" stack off) || fail "stack off exited non-zero: $out"
  case $out in "Stacking is off now."*) ;; *) fail "stack off did not say stacking is off: $out" ;; esac
  [ "$(jq -c '.stack' "$(settings)")" = false ] || fail "the file does not hold \"stack\": false: $(cat "$(settings)")"
  [ "$(jq -c '{profiles, archive, tests, approval, chain}' "$(settings)")" = "$before" ] || fail "stack off changed the rest: $(cat "$(settings)")"
  stack_says off
  case $("$E" stack) in *'Turn it on with: ocnus stack on'*) ;; *) fail "stack, off, does not say how to turn it on: $("$E" stack)" ;; esac
  "$E" profile ls >/dev/null || fail "profile ls exited non-zero after the changes"
  archive_says on
  tests_says queue
  approval_says off
  chain_says off
}

# With no file yet, turning it on makes one, with every profile on the
# defaults.
case_stack_on_makes_a_missing_file() {
  "$E" stack on >/dev/null || fail "stack on exited non-zero with no file"
  [ "$(jq -c '.stack' "$(settings)" 2>&1)" = true ] || fail "the file made does not hold \"stack\": true: $(cat "$(settings)" 2>&1)"
  [ "$(all_values)" = "$(printf '%s\n' 'build opus xhigh' 'reviewer opus xhigh' 'verifier opus xhigh' 'write-up opus xhigh')" ] ||
    fail "the file made does not name every profile on the defaults: $(cat "$(settings)" 2>&1)"
  stack_says on
}

# Anything but on or off, or nothing, is refused, and the file is left as it
# was.
case_stack_refuses_anything_else() {
  settings_made
  local v
  for v in yes true ON On 1 false '' 'on off' --on --off; do refuses_stack 'on or off' "$v"; done
  refuses_stack 'usage: ocnus stack' on --json
  refuses_stack 'usage: ocnus stack' --json off
  refuses_stack 'usage: ocnus stack' on off
  "$E" stack on >/dev/null
  refuses_stack 'on or off' yes
  [ "$(jq -c '.stack' "$(settings)")" = true ] || fail "a refusal undid the setting: $(cat "$(settings)")"
}

# A "stack" that is not true or false makes the file not valid settings:
# stack and status say so, and nothing mends it on top.
case_stack_says_a_broken_value() {
  stub_core
  "$E" install >/dev/null
  local body want
  while IFS='|' read -r body want; do
    settings_file "$body"
    if out=$("$E" stack 2>&1); then fail "stack exited zero with the file '$body': $out"; continue; fi
    case $out in *"$(settings) is not valid settings: $want"*) ;; *) fail "the file '$body' did not give '$want': $out" ;; esac
    if out=$("$E" stack --json 2>&1); then fail "stack --json exited zero with the file '$body': $out"; fi
    if out=$("$E" status 2>&1); then fail "status exited zero with the file '$body'"; fi
    case $out in *"problem    $(settings) is not valid settings: $want"*) ;; *) fail "status did not report '$want': $out" ;; esac
    refuses_stack "$want" on
  done <<'EOF'
{"stack":"on"}|its "stack" is "on", which is not true or false
{"stack":1,"profiles":{}}|its "stack" is 1, which is not true or false
{"stack":null}|its "stack" is null, which is not true or false
{"stack":{"on":true}}|its "stack" is {"on":true}, which is not true or false
EOF
  settings_file '{"stack":true,"chain":false,"archive":true,"tests":"queue","profiles":{"build":{"effort":"high"}}}'
  "$E" status >/dev/null || fail "status reported a file with \"stack\": true"
  "$E" profile ls >/dev/null || fail "profile ls refused a file with \"stack\": true"
  archive_says on
  tests_says queue
  chain_says off
  stack_says on
}

# --- the layouts left out ---------------------------------------------------

# A "layouts" that is not an object whose "off" is a list of strings makes
# the file not valid settings: profile ls and status say so, and install
# --leave-out leaves the file as it was. install with no flag notes it, and
# links every layout, as it would with no choice kept. A list of strings is
# valid, whatever layouts it names.
case_layouts_says_a_broken_value() {
  stub_core
  "$E" install >/dev/null
  local body want before
  while IFS='|' read -r body want; do
    settings_file "$body"
    before=$(cksum < "$(settings)")
    if out=$("$E" profile ls 2>&1); then fail "profile ls exited zero with the file '$body': $out"; continue; fi
    case $out in *"$(settings) is not valid settings: $want"*) ;; *) fail "the file '$body' did not give '$want': $out" ;; esac
    if out=$("$E" status 2>&1); then fail "status exited zero with the file '$body'"; fi
    case $out in *"problem    $(settings) is not valid settings: $want"*) ;; *) fail "status did not report '$want': $out" ;; esac
    if out=$("$E" install --leave-out test < /dev/null 2>&1); then fail "install --leave-out test exited zero with the file '$body': $out"; fi
    case $out in *"$(settings) is not valid settings: $want"*) ;; *) fail "install --leave-out test with the file '$body' did not give '$want': $out" ;; esac
    [ "$(cksum < "$(settings)")" = "$before" ] || fail "install --leave-out test changed the file '$body': $(cat "$(settings)")"
    [ -L "$HOME/.config/herdr-app/layouts/test.json" ] || fail "install --leave-out test with the file '$body' removed the test layout's link"
    out=$("$E" install < /dev/null 2>&1) || fail "install exited non-zero with the file '$body': $out"
    case $out in *"every layout is linked"*"$want"*) ;; *) fail "install with the file '$body' did not note that every layout is linked: $out" ;; esac
  done <<'EOF'
{"layouts":"vibe"}|its "layouts" is "vibe", which is not an object like {"off":["vibe"]}
{"layouts":null}|its "layouts" is null, which is not an object like {"off":["vibe"]}
{"layouts":{}}|its "layouts" is {}, which is not an object like {"off":["vibe"]}
{"layouts":{"off":"vibe"}}|its "layouts" is {"off":"vibe"}, which is not an object like {"off":["vibe"]}
{"layouts":{"off":["vibe",1]}}|its "layouts" is {"off":["vibe",1]}, which is not an object like {"off":["vibe"]}
EOF
  settings_file '{"layouts":{"off":["nope","default"]},"stack":true,"profiles":{"build":{"effort":"high"}}}'
  "$E" status >/dev/null || fail "status reported a file whose \"layouts\" leaves out a list of strings"
  "$E" profile ls >/dev/null || fail "profile ls refused a file whose \"layouts\" leaves out a list of strings"
  stack_says on
  out=$("$E" install < /dev/null 2>&1) || fail "install exited non-zero with a file that names default: $out"
  [ -L "$HOME/.config/herdr-app/layouts/default.json" ] || fail "install with a file that names default left default unlinked: $out"
  case $out in *"left out"*) fail "install with a file that names default and nope said a layout is left out: $out" ;; esac
}

# --- the update channel -----------------------------------------------------

# Whether `ocnus channel` and its --json form both say the channel is $1
# (release or next), the JSON naming the settings file and nothing else.
channel_says() {
  local want=$1 out
  out=$("$E" channel 2>&1) || { fail "channel exited non-zero: $out"; return; }
  case $out in "The channel is $want:"*) ;; *) fail "channel did not say the channel is $want: $out" ;; esac
  out=$("$E" channel --json 2>&1) || { fail "channel --json exited non-zero: $out"; return; }
  [ "$(printf '%s\n' "$out" | grep -c '')" = 1 ] || fail "channel --json is not one line: $out"
  printf '%s' "$out" | jq -e --arg f "$(settings)" --arg v "$want" '.file == $f and .channel == $v and length == 2' >/dev/null ||
    fail "channel --json does not say $want for $(settings): $out"
}

# Run `channel` with the arguments given, which it must refuse with a message
# holding $1, leaving the settings file byte for byte as it was.
refuses_channel() {
  local want=$1 before out
  shift
  before=$(cksum < "$(settings)")
  if out=$("$E" channel "$@" 2>&1); then fail "channel $* exited zero: $out"; fi
  case $out in *"$want"*) ;; *) fail "channel $* did not say $want: $out" ;; esac
  [ "$(cksum < "$(settings)")" = "$before" ] || fail "channel $* changed the file: $(cat "$(settings)")"
}

# The channel is release with no file, and with the file install makes,
# which has no "channel" in it; update adds none either. Before this change
# there was no channel, and `ocnus channel` printed the help.
case_channel_is_release_by_default() {
  channel_says release
  [ ! -e "$(settings)" ] || fail "channel made the file"
  settings_made
  channel_says release
  jq -e 'has("channel") | not' "$(settings)" >/dev/null || fail "install wrote \"channel\": $(cat "$(settings)")"
  "$E" update --no-pull >/dev/null || fail "update exited non-zero"
  channel_says release
  jq -e 'has("channel") | not' "$(settings)" >/dev/null || fail "update wrote \"channel\": $(cat "$(settings)")"
  case $("$E" help 2>&1) in
    *'ocnus channel [release|next|--json]'*) ;;
    *) fail "the help does not name ocnus channel" ;;
  esac
}

# next and release set "channel" in the file, and say what update installs
# now, and every other setting stays as it was.
case_channel_next_and_release_keep_the_rest() {
  settings_made
  "$E" profile set build effort high >/dev/null || fail "could not set the build's effort to start from"
  "$E" linear archive on >/dev/null || fail "could not turn archiving on to start from"
  "$E" tests queue >/dev/null || fail "could not have the test runs queue to start from"
  "$E" approval --breakdown off >/dev/null || fail "could not turn the breakdown approval off to start from"
  "$E" chain off >/dev/null || fail "could not turn the chain off to start from"
  "$E" stack on >/dev/null || fail "could not turn stacking on to start from"
  "$E" billing api >/dev/null || fail "could not set billing to api to start from"
  local before
  before=$(jq -c '{profiles, archive, tests, approval, chain, stack, billing}' "$(settings)")
  out=$("$E" channel next) || fail "channel next exited non-zero: $out"
  case $out in "The channel is next now. The next ocnus update installs the latest merge build, @johngaynor/ocnus@next."*) ;; *) fail "channel next did not say the channel is next: $out" ;; esac
  [ "$(jq -c '.channel' "$(settings)")" = '"next"' ] || fail "the file does not hold \"channel\": \"next\": $(cat "$(settings)")"
  [ "$(jq -c '{profiles, archive, tests, approval, chain, stack, billing}' "$(settings)")" = "$before" ] || fail "channel next changed the rest: $(cat "$(settings)")"
  channel_says next
  case $("$E" channel) in *'Go back to the latest release with: ocnus channel release'*) ;; *) fail "channel, on next, does not say how to go back: $("$E" channel)" ;; esac
  out=$("$E" channel release) || fail "channel release exited non-zero: $out"
  case $out in "The channel is release now. The next ocnus update installs the latest release, @johngaynor/ocnus@latest"*) ;; *) fail "channel release did not say the channel is release: $out" ;; esac
  [ "$(jq -c '.channel' "$(settings)")" = '"release"' ] || fail "the file does not hold \"channel\": \"release\": $(cat "$(settings)")"
  [ "$(jq -c '{profiles, archive, tests, approval, chain, stack, billing}' "$(settings)")" = "$before" ] || fail "channel release changed the rest: $(cat "$(settings)")"
  channel_says release
  case $("$E" channel) in *'Switch to the latest merge build with: ocnus channel next'*'once, without changing the channel: ocnus update --next'*) ;;
    *) fail "channel, on release, does not say how to switch, or how to take one merge build: $("$E" channel)" ;; esac
  "$E" profile ls >/dev/null || fail "profile ls exited non-zero after the changes"
  archive_says on
  tests_says queue
  approval_says off
  chain_says off
  stack_says on
  billing_says api
}

# With no file yet, setting it makes one, with every profile on the
# defaults.
case_channel_next_makes_a_missing_file() {
  "$E" channel next >/dev/null || fail "channel next exited non-zero with no file"
  [ "$(jq -c '.channel' "$(settings)" 2>&1)" = '"next"' ] || fail "the file made does not hold \"channel\": \"next\": $(cat "$(settings)" 2>&1)"
  [ "$(all_values)" = "$(printf '%s\n' 'build opus xhigh' 'reviewer opus xhigh' 'verifier opus xhigh' 'write-up opus xhigh')" ] ||
    fail "the file made does not name every profile on the defaults: $(cat "$(settings)" 2>&1)"
  channel_says next
}

# Anything but release, next or --json, or nothing, is refused, naming what
# it takes, and the file is left as it was.
case_channel_refuses_anything_else() {
  settings_made
  local takes='release or next' v
  for v in Next NEXT Release latest beta stable on off true '' --next --release json --JSON 'next release'; do refuses_channel "$takes" "$v"; done
  refuses_channel 'usage: ocnus channel' next release
  refuses_channel 'usage: ocnus channel' next --json
  refuses_channel 'usage: ocnus channel' --json next
  refuses_channel 'usage: ocnus channel' --json --json
  refuses_channel 'usage: ocnus channel' release extra
  "$E" channel next >/dev/null
  refuses_channel "$takes" yes
  [ "$(jq -c '.channel' "$(settings)")" = '"next"' ] || fail "a refusal undid the setting: $(cat "$(settings)")"
}

# A "channel" that is not release or next makes the file not valid
# settings: channel, channel --json and status say so, and nothing mends it
# on top.
case_channel_says_a_broken_value() {
  stub_core
  "$E" install >/dev/null
  local body want plain
  while IFS='|' read -r body want; do
    settings_file "$body"
    if out=$("$E" channel 2>&1); then fail "channel exited zero with the file '$body': $out"; continue; fi
    case $out in *"$(settings) is not valid settings: $want"*) ;; *) fail "the file '$body' did not give '$want': $out" ;; esac
    plain=$out
    if out=$("$E" channel --json 2>&1); then fail "channel --json exited zero with the file '$body': $out"; fi
    [ "$out" = "$plain" ] || fail "channel --json did not refuse the file '$body' as channel does: $out"
    if out=$("$E" status 2>&1); then fail "status exited zero with the file '$body'"; fi
    case $out in *"problem    $(settings) is not valid settings: $want"*) ;; *) fail "status did not report '$want': $out" ;; esac
    refuses_channel "$want" next
  done <<'EOF'
{"channel":"Next"}|its "channel" is "Next", which is not release or next
{"channel":"latest","profiles":{}}|its "channel" is "latest", which is not release or next
{"channel":true}|its "channel" is true, which is not release or next
{"channel":null}|its "channel" is null, which is not release or next
{"channel":{"tag":"next"}}|its "channel" is {"tag":"next"}, which is not release or next
EOF
  settings_file '{"channel":"next","stack":true,"chain":false,"archive":true,"tests":"queue","profiles":{"build":{"effort":"high"}}}'
  "$E" status >/dev/null || fail "status reported a file with \"channel\": \"next\""
  "$E" profile ls >/dev/null || fail "profile ls refused a file with \"channel\": \"next\""
  archive_says on
  tests_says queue
  chain_says off
  stack_says on
  channel_says next
}

# A clone updates with git pull, so the channel has no effect there:
# channel, and channel next and release, still show and set it, and say so.
# An npm install, which has no .git, says nothing of a clone. --json says the
# same either way.
case_channel_on_a_clone_says_it_has_no_effect() {
  local clone='a clone of ocnus, which ocnus update pulls with git, so the channel has no effect here' args
  settings_made
  for args in '' next release; do
    # shellcheck disable=SC2086
    out=$("$E" channel $args 2>&1) || fail "channel $args exited non-zero on a clone: $out"
    case $out in *"$clone"*) ;; *) fail "channel $args did not say it has no effect on a clone: $out" ;; esac
  done
  out=$("$E" channel --json 2>&1)
  case $out in *clone*) fail "channel --json spoke of a clone: $out" ;; esac
  rmdir "$REPO/.git"
  for args in '' next release; do
    # shellcheck disable=SC2086
    out=$("$E" channel $args 2>&1) || fail "channel $args exited non-zero on an npm install: $out"
    case $out in *clone*) fail "channel $args spoke of a clone on an npm install: $out" ;; esac
  done
  channel_says release
}

# --- the forge --------------------------------------------------------------

# Whether `ocnus forge` and its --json form both say the forge is $1 (github
# or gitlab), the JSON naming the settings file and nothing else.
forge_says() {
  local want=$1 name=GitHub out
  [ "$want" = github ] || name=GitLab
  out=$("$E" forge 2>&1) || { fail "forge exited non-zero: $out"; return; }
  case $out in "The forge is $name:"*) ;; *) fail "forge did not say the forge is $name: $out" ;; esac
  out=$("$E" forge --json 2>&1) || { fail "forge --json exited non-zero: $out"; return; }
  [ "$(printf '%s\n' "$out" | grep -c '')" = 1 ] || fail "forge --json is not one line: $out"
  jq -e --arg f "$(settings)" --arg v "$want" '.file == $f and .forge == $v and length == 2' <<< "$out" >/dev/null ||
    fail "forge --json does not say $want for $(settings): $out"
}

# Run `forge` with the arguments given, which it must refuse with a message
# holding $1, leaving the settings file byte for byte as it was.
refuses_forge() {
  local want=$1 before out
  shift
  before=$(file_sum "$(settings)")
  if out=$("$E" forge "$@" 2>&1); then fail "forge $* exited zero: $out"; fi
  case $out in *"$want"*) ;; *) fail "forge $* did not say $want: $out" ;; esac
  [ "$(file_sum "$(settings)")" = "$before" ] || fail "forge $* changed the file: $(cat "$(settings)" 2>&1)"
}

# The forge is github with no file, and with the file install makes, which
# has no "forge" in it; update adds none either. So a machine that has never
# chosen is on GitHub. Before this change there was no forge, and `ocnus
# forge` printed the help.
case_forge_is_github_by_default() {
  forge_says github
  [ ! -e "$(settings)" ] || fail "forge made the file"
  settings_made
  forge_says github
  jq -e 'has("forge") | not' "$(settings)" >/dev/null || fail "install wrote \"forge\": $(cat "$(settings)")"
  "$E" update --no-pull >/dev/null || fail "update exited non-zero"
  forge_says github
  jq -e 'has("forge") | not' "$(settings)" >/dev/null || fail "update wrote \"forge\": $(cat "$(settings)")"
  case $("$E" forge) in
    *'Switch to GitLab, on gitlab.com or a GitLab of your own, with: ocnus forge gitlab'*) ;;
    *) fail "forge, on GitHub, does not say how to switch to GitLab: $("$E" forge)" ;;
  esac
  case $("$E" help 2>&1) in
    *'ocnus forge [github|gitlab|--json]'*) ;;
    *) fail "the help does not name ocnus forge" ;;
  esac
}

# gitlab and github set "forge" in the file, and say what ocnus does on it,
# and every other setting stays as it was. On GitLab, forge names what GitLab
# needs, glab signed in, and how to go back, and says nothing does not work
# there yet, as all of it does: task replay too, and with stacking on,
# forge gitlab does not say that slices do not stack there, as they do.
# Choosing the forge that is set is no switch, and is not refused.
case_forge_gitlab_and_github_keep_the_rest() {
  settings_made
  "$E" profile set build effort high >/dev/null || fail "could not set the build's effort to start from"
  "$E" linear archive on >/dev/null || fail "could not turn archiving on to start from"
  "$E" tests queue >/dev/null || fail "could not have the test runs queue to start from"
  "$E" chain off >/dev/null || fail "could not turn the chain off to start from"
  "$E" stack on >/dev/null || fail "could not turn stacking on to start from"
  "$E" channel next >/dev/null || fail "could not set the channel to next to start from"
  local before out
  before=$(jq -c '{profiles, archive, tests, chain, stack, channel}' "$(settings)")
  out=$("$E" forge gitlab) || fail "forge gitlab exited non-zero: $out"
  case $out in "The forge is GitLab now: ocnus opens and watches merge requests on GitLab, on gitlab.com or a GitLab of your own, with glab"*'Sign glab in with: glab auth login, and for a GitLab of your own: glab auth login --hostname <its host>'*) ;;
    *) fail "forge gitlab did not say the forge is GitLab, and to sign glab in: $out" ;; esac
  case $out in *[Ss]tack*) fail "forge gitlab, with stacking on, says slices do not stack there: $out" ;; esac
  case $out in *[Yy]et* | *[Rr]eplay*) fail "forge gitlab says something does not work on GitLab yet: $out" ;; esac
  [ "$(jq -c '.forge' "$(settings)")" = '"gitlab"' ] || fail "the file does not hold \"forge\": \"gitlab\": $(cat "$(settings)")"
  [ "$(jq -c '{profiles, archive, tests, chain, stack, channel}' "$(settings)")" = "$before" ] || fail "forge gitlab changed the rest: $(cat "$(settings)")"
  forge_says gitlab
  out=$("$E" forge)
  case $out in *'Sign glab in with: glab auth login'*) ;; *) fail "forge, on GitLab, does not say to sign glab in: $out" ;; esac
  case $out in *[Yy]et* | *[Rr]eplay*) fail "forge, on GitLab, says something does not work there yet: $out" ;; esac
  case $out in *[Ss]tack*) fail "forge, on GitLab, says stacked slices do not work there: $out" ;; esac
  case $out in *"task answer"*) fail "forge, on GitLab, says task answer's merge does not work there: $out" ;; esac
  case $out in *'Go back to GitHub with: ocnus forge github'*) ;; *) fail "forge, on GitLab, does not say how to go back: $out" ;; esac
  out=$("$E" forge gitlab) || fail "forge gitlab on GitLab exited non-zero: $out"
  forge_says gitlab
  out=$("$E" forge github) || fail "forge github exited non-zero: $out"
  case $out in "The forge is GitHub now: ocnus opens and watches pull requests on github.com with gh"*) ;;
    *) fail "forge github did not say the forge is GitHub: $out" ;; esac
  [ "$(jq -c '.forge' "$(settings)")" = '"github"' ] || fail "the file does not hold \"forge\": \"github\": $(cat "$(settings)")"
  [ "$(jq -c '{profiles, archive, tests, chain, stack, channel}' "$(settings)")" = "$before" ] || fail "forge github changed the rest: $(cat "$(settings)")"
  forge_says github
  "$E" profile ls >/dev/null || fail "profile ls exited non-zero after the changes"
  archive_says on
  tests_says queue
  chain_says off
  stack_says on
  channel_says next
}

# With no file yet, setting it makes one, with every profile on the
# defaults.
case_forge_gitlab_makes_a_missing_file() {
  "$E" forge gitlab >/dev/null || fail "forge gitlab exited non-zero with no file"
  [ "$(jq -c '.forge' "$(settings)" 2>&1)" = '"gitlab"' ] || fail "the file made does not hold \"forge\": \"gitlab\": $(cat "$(settings)" 2>&1)"
  [ "$(all_values)" = "$(printf '%s\n' 'build opus xhigh' 'reviewer opus xhigh' 'verifier opus xhigh' 'write-up opus xhigh')" ] ||
    fail "the file made does not name every profile on the defaults: $(cat "$(settings)" 2>&1)"
  forge_says gitlab
}

# Anything but github, gitlab or --json, or nothing, is refused, naming what
# it takes, and the file is left as it was.
case_forge_refuses_anything_else() {
  settings_made
  local takes='github or gitlab' v
  for v in bitbucket GitLab GITHUB Github gitea on off true '' --gitlab --github json --JSON 'gitlab github'; do refuses_forge "$takes" "$v"; done
  refuses_forge 'usage: ocnus forge' gitlab github
  refuses_forge 'usage: ocnus forge' gitlab --json
  refuses_forge 'usage: ocnus forge' --json gitlab
  refuses_forge 'usage: ocnus forge' --json --json
  refuses_forge 'usage: ocnus forge' github extra
  "$E" forge gitlab >/dev/null
  refuses_forge "$takes" bitbucket
  [ "$(jq -c '.forge' "$(settings)")" = '"gitlab"' ] || fail "a refusal undid the setting: $(cat "$(settings)")"
}

# A "forge" that is not github or gitlab makes the file not valid settings:
# forge, forge --json and status say so, and nothing mends it on top.
case_forge_says_a_broken_value() {
  stub_core
  settings_made
  local body want plain
  while IFS='|' read -r body want; do
    settings_file "$body"
    if out=$("$E" forge 2>&1); then fail "forge exited zero with the file '$body': $out"; continue; fi
    case $out in *"$(settings) is not valid settings: $want"*) ;; *) fail "the file '$body' did not give '$want': $out" ;; esac
    plain=$out
    if out=$("$E" forge --json 2>&1); then fail "forge --json exited zero with the file '$body': $out"; fi
    [ "$out" = "$plain" ] || fail "forge --json did not refuse the file '$body' as forge does: $out"
    if out=$("$E" status 2>&1); then fail "status exited zero with the file '$body'"; fi
    case $out in *"problem    $(settings) is not valid settings: $want"*) ;; *) fail "status did not report '$want': $out" ;; esac
    refuses_forge "$want" gitlab
  done <<'EOF'
{"forge":"bitbucket"}|its "forge" is "bitbucket", which is not github or gitlab
{"forge":"GitLab","profiles":{}}|its "forge" is "GitLab", which is not github or gitlab
{"forge":true}|its "forge" is true, which is not github or gitlab
{"forge":null}|its "forge" is null, which is not github or gitlab
{"forge":{"host":"gitlab.com"}}|its "forge" is {"host":"gitlab.com"}, which is not github or gitlab
EOF
  settings_file '{"forge":"gitlab","channel":"next","stack":true,"chain":false,"archive":true,"tests":"queue","profiles":{"build":{"effort":"high"}}}'
  "$E" profile ls >/dev/null || fail "profile ls refused a file with \"forge\": \"gitlab\""
  archive_says on
  tests_says queue
  chain_says off
  channel_says next
  forge_says gitlab
}

# --- without jq -------------------------------------------------------------

# Each command of the settings file, and usage, stops without jq, saying it
# is not installed: shown alone, and with --json where it has one, and set,
# which leaves the file as it was. Each row is a command line to show, or a
# refuses_* helper and the setting it is refused, whose failure names the
# command it ran.
case_commands_need_jq() {
  settings_made
  hide_cmd jq
  local kind words fn out
  while read -r kind words; do
    case $kind in
      show)
        # shellcheck disable=SC2086
        out=$("$E" $words 2>&1 </dev/null) && fail "$words exited zero without jq: $out"
        case $out in *"jq is not installed"*) ;; *) fail "$words did not say jq is missing: $out" ;; esac ;;
      set)
        fn=${words%% *}
        # shellcheck disable=SC2086
        "$fn" 'jq is not installed' ${words#* } </dev/null ;;
    esac
  done <<'ROWS'
show profile ls
set  refuses_set build effort high
show linear archive
set  refuses_archive on
show linear moves ABC
set  refuses_moves ABC prs-open leave
show tests
set  refuses_tests queue
show approval
show approval --json
set  refuses_approval --breakdown off
set  refuses_approval --rebuild off
show billing
show billing --json
set  refuses_billing api
show chain
show chain --json
set  refuses_chain off
show stack
show stack --json
set  refuses_stack on
show channel
show channel --json
set  refuses_channel next
show forge
show forge --json
set  refuses_forge gitlab
show usage
show usage --json
ROWS
}

# --- a write that fails -----------------------------------------------------

# Run each of the ten commands that write the settings file, from the file
# `install` made, which holds none of the values they set, and check that
# each one's write fails as it must: the command exits non-zero, saying
# "could not change <file>, so it is as it was.", and leaves the file byte
# for byte as it was, with no temporary file beside it. $1 says what made
# the writes fail, for the messages.
every_write_fails() {
  local why=$1 args before out f
  for args in 'approval --breakdown off' 'approval --rebuild off' 'linear archive on' 'billing api' 'chain off' 'channel next' \
    'forge gitlab' 'linear moves ABC prs-open leave' 'profile set build effort high' 'stack on' 'tests queue'; do
    before=$(file_sum "$(settings)")
    # shellcheck disable=SC2086
    if out=$("$E" $args 2>&1); then fail "$args exited zero $why: $out"; fi
    case $out in
      *"could not change $(settings), so it is as it was."*) ;;
      *) fail "$args did not say it could not change the file $why: $out" ;;
    esac
    [ "$(file_sum "$(settings)")" = "$before" ] || fail "$args changed the file $why: $(cat "$(settings)" 2>&1)"
    for f in "$(settings)".ocnus.*; do [ ! -e "$f" ] || fail "$args left $f behind $why"; done
  done
}

# Each setter checks what the new file holds, with a check of its own,
# before it takes the old one's place. A jq that hands the file back as it
# was for each command's change, and is the real jq for every other call,
# makes a new file that still holds the old value, which each check must
# catch.
case_every_setter_checks_the_file_it_wrote() {
  settings_made
  { printf '#!/usr/bin/env bash\nreal=%q\n' "$(command -v jq)"; cat <<'EOF'; } | stand_in "$TMP/bin/jq"
for a in "$@"; do
  case $a in
    '.approval[$k] = $on' | '.archive = $on' | '.billing = $v' | '.chain = $on' | '.channel = $v' | '.forge = $v' | \
      '.profiles[$p][$f] = $v' | '.stack = $on' | '.tests = $v' | *'.teams[$team].moves[$move] = $to'*) exec cat ;;
  esac
done
exec "$real" "$@"
EOF
  every_write_fails 'with a change that changed nothing'
}

# A new file that cannot be written beside the settings file, as in a folder
# that cannot be written, fails each write the same way.
case_every_setter_leaves_the_file_when_it_cannot_write() {
  settings_made
  chmod 500 "$HOME/.config/ocnus"
  # As root the folder can still be written, so there is nothing to test.
  if [ -w "$HOME/.config/ocnus" ]; then chmod 700 "$HOME/.config/ocnus"; return; fi
  every_write_fails 'in a folder it cannot write'
  chmod 700 "$HOME/.config/ocnus"
}

# --- in Herdr ---------------------------------------------------------------

# The default layout puts the settings button at the right end of the tab
# bar: the tab bar's block becomes a row of the tabs, which take the room
# and drag the window as before, and the button. The names mod, which draws
# nothing, comes after it (see case_default_layout_places_names in test/install.sh).
case_layouts_place_agent_settings() {
  jq -e '
    def nodes: ., (.children[]? | nodes);
    [nodes | select(.type == "row" and ([.children[]? | .content.mod] == ["tabs", "agent-settings", "names"]))] as $rows
    | ($rows | length) == 1
      and $rows[0].size.px == 42
      and $rows[0].resizable == false
      and ($rows[0].children[0] | .id == "tabs" and .size.weight == 1 and .window_drag == true)
      and ($rows[0].children[1] | .id == "agent-settings" and .type == "block" and (.size.px > 0))
      and ([nodes | select(.content.mod? == "tabs" or .content.mod? == "agent-settings")] | length) == 2' \
    "$ROOT/herdr/layouts/default.json" >/dev/null || fail "default.json does not put agent-settings beside tabs in a 42px row"
  jq -e '.place == "none" and .title == "Ocnus settings"' "$ROOT/herdr/mods/agent-settings/mod.json" >/dev/null 2>&1 ||
    fail "herdr/mods/agent-settings/mod.json is not placed by the layouts alone: $(cat "$ROOT/herdr/mods/agent-settings/mod.json" 2>&1)"
  [ -f "$ROOT/herdr/mods/agent-settings/main.js" ] || fail "there is no herdr/mods/agent-settings/main.js"
}

# The mod holds no rules: it reads what ocnus lists, choices included,
# and the breakdown approval and the rebuild approval, both with `approval
# --json`, the chain, archiving, the tests setting, billing, stacking, host
# recording and the update channel, each with its own --json,
# and the spaces, with `space ls --json`, and each one's auto merge, with
# `space automerge <name> --json`, whose entries spaces.js makes, and changes
# a value with ocnus. It reads no file: the settings file is ocnus's to read
# and write. The popup draws a row for each space ocnus listed, after the
# settings.
case_agent_settings_mod_asks_ocnus() {
  local f=$ROOT/herdr/mods/agent-settings/main.js want part
  [ -f "$f" ] || { fail "there is no herdr/mods/agent-settings/main.js"; return; }
  for want in '["space", "automerge", space, "--json"]' '["space", "automerge", space, "on"]' '["space", "automerge", space, "off"]' \
    'value: (got) => got?.automerge,'; do
    grep -qF -- "$want" "$ROOT/herdr/mods/agent-settings/spaces.js" || fail "spaces.js does not use $want"
  done
  part=$(awk '/^  async read\(\) \{/{ on = 1 } on && !/^ *\/\// { print } on && /^  }$/{ exit }' "$f")
  for want in 'this.ask(["space", "ls", "--json"], ' 'const spaces = listed.got === undefined ? null : listed.got.map(automergeSetting);' \
    'await Promise.all((spaces ?? []).map((setting) => this.ask(setting.read, setting.value)));' \
    '(spaces ?? []).forEach((setting, i) => { this.values[setting.key] = merges[i].got; });' 'this.spaces = spaces;' \
    '[profiles, listed, ...reads, ...merges].map((a) => a.error)'; do
    case $part in *"$want"*) ;; *) fail "read() does not have: $want" ;; esac
  done
  part=$(awk '/^  menu\(s, key\) \{/{ on = 1 } on && !/^ *\/\// { print } on && /^  }$/{ exit }' "$f")
  case $part in *'for (const setting of s.spaces ?? []) items.push(this.settingRow(setting, s.values?.[setting.key], s.busy, key, t));'*) ;;
    *) fail "menu() does not draw a settingRow() for each space: $part" ;; esac
  for want in '"profile", "ls", "--json"' '"profile", "set"' '.models' '.efforts' \
    '["approval", "--json"]' '["linear", "archive", "--json"]' '["tests", "--json"]' \
    '["approval", "--breakdown", "on"]' '["approval", "--breakdown", "off"]' \
    '["approval", "--rebuild", "on"]' '["approval", "--rebuild", "off"]' \
    '["linear", "archive", "on"]' '["linear", "archive", "off"]' \
    '["tests", "share"]' '["tests", "queue"]' \
    '["billing", "--json"]' '["billing", "api"]' '["billing", "subscription"]' \
    '["chain", "--json"]' '["chain", "on"]' '["chain", "off"]' \
    '["stack", "--json"]' '["stack", "on"]' '["stack", "off"]' \
    '["host", "--json"]' '["host", "on"]' '["host", "off"]' \
    '["channel", "--json"]' '["channel", "release"]' '["channel", "next"]'; do
    grep -qF -- "$want" "$f" || fail "main.js does not use $want"
  done
  # Its code, without comments or the sample `herdr-app check` draws.
  local code
  code=$(awk '/^const SAMPLE = /{ skip = 1 } !skip && !/^ *\/\//{ print } skip && /^};/{ skip = 0 }' "$f")
  for want in '"xhigh"' '"opus"' '"write-up"' 'claude-' 'settings.json' 'readTextFile' 'writeTextFile' 'watchFolder'; do
    case $code in *"$want"*) fail "main.js names $want outside its sample: that is ocnus's to say" ;; esac
  done
  # It runs a command only in ocnus(): ocnus, and readlink to find
  # the copy it is linked from, and nothing else.
  local runner rest runs
  runner=$(printf '%s\n' "$code" | awk '/^  async ocnus\(args[,)]/{ on = 1 } on { print } on && /^  }/{ exit }')
  [ -n "$runner" ] || { fail "main.js has no ocnus(args)"; return; }
  rest=$(printf '%s\n' "$code" | awk '/^  async ocnus\(args[,)]/{ on = 1 } !on { print } on && /^  }/{ on = 0 }')
  case $rest in *'exec('*) fail "main.js runs a command outside ocnus(): $(printf '%s\n' "$rest" | grep -F 'exec(')" ;; esac
  runs=$(printf '%s\n' "$runner" | grep -o 'exec([^,]*' | grep -vx 'exec(tried' | grep -vx 'exec(this\.cmd' | grep -vx 'exec("readlink"')
  [ -z "$runs" ] || fail "ocnus() runs something other than ocnus: $runs"
}

# The entry of SETTINGS in the agent settings mod whose key is $1, from its
# key to the line that closes it.
setting_entry() {
  awk -v key="$1" '
    /^const SETTINGS = \[/ { in_settings = 1; next }
    in_settings && /^\];/ { exit }
    in_settings && $0 ~ "^    key: \"" key "\"," { on = 1 }
    on { print }
    on && /^  },?$/ { exit }' "$ROOT/herdr/mods/agent-settings/main.js"
}

# `host off` waits for a running recorder to stop for longer than the mod
# gives a command by default, so the host row carries a timeout of its own,
# longer than that wait, and toggle() hands it to ocnus(), which runs the
# command with it. The wait is read from host_stop in cli/lib/host.sh, which
# host_off calls: its number of tries times the sleep between them.
case_agent_settings_host_row_waits_for_host_off() {
  local f=$ROOT/herdr/mods/agent-settings/main.js entry off tries pause wait timeout runner toggle
  [ -f "$f" ] || { fail "there is no herdr/mods/agent-settings/main.js"; return; }
  entry=$(setting_entry host)
  [ -n "$entry" ] || { fail "main.js's SETTINGS has no host entry"; return; }
  off=$(awk '/^host_off\(\) \{/{ on = 1 } on { print } on && /^}/{ exit }' "$ROOT/cli/lib/host.sh")
  grep -q '^ *host_stop ||' <<<"$off" || { fail "host off does not stop the recorder with host_stop: $off"; return; }
  off=$(awk '/^host_stop\(\) \{/{ on = 1 } on { print } on && /^}/{ exit }' "$ROOT/cli/lib/host.sh")
  tries=$(printf '%s\n' "$off" | sed -n 's/.*"$tries" -le \([0-9][0-9]*\).*/\1/p')
  pause=$(printf '%s\n' "$off" | sed -n 's/^ *sleep \([0-9.][0-9.]*\)$/\1/p')
  [ -n "$tries" ] && [ -n "$pause" ] || { fail "could not read how long host off waits for the recorder: $off"; return; }
  wait=$(awk -v n="$tries" -v s="$pause" 'BEGIN { printf "%d", n * s * 1000 }')
  timeout=$(printf '%s\n' "$entry" | sed -n 's/^ *timeout: \([0-9][0-9]*\),$/\1/p')
  [ -n "$timeout" ] || { fail "the host entry carries no timeout: $entry"; return; }
  [ "$timeout" -gt "$wait" ] || fail "the host entry's timeout, ${timeout}ms, is not longer than host off's wait, ${wait}ms"
  runner=$(awk '/^  async ocnus\(args[,)]/{ on = 1 } on { print } on && /^  }/{ exit }' "$f")
  case $runner in "  async ocnus(args, timeout = TIMEOUT_MS) {"*) ;; *) fail "ocnus() takes no timeout, with TIMEOUT_MS when none is given: $runner" ;; esac
  [ "$(printf '%s\n' "$runner" | grep -c 'exec(tried, args, { timeout })\|exec(this\.cmd, args, { timeout })')" = 2 ] ||
    fail "ocnus() does not run ocnus with the timeout it was given: $runner"
  toggle=$(awk '/^  toggle\(setting, to, cx\) \{/{ on = 1 } on { print } on && /^  }/{ exit }' "$f")
  case $toggle in *'this.ocnus(to.set, setting.timeout)'*) ;; *) fail "toggle() does not hand the setting's timeout to ocnus(): $toggle" ;; esac
}

# The host row marks what `host --json` says: its value() reads the one key
# that JSON has, and the value whose `is` is what it prints, off and then
# on, is the one labelled so and set with the command of that name. So the
# row shows off before `host on`, on after it, and off after `host off`.
case_agent_settings_host_row_marks_what_host_json_says() {
  local entry out key state
  entry=$(setting_entry host)
  [ -n "$entry" ] || { fail "main.js's SETTINGS has no host entry"; return; }
  rm -rf "$(host_dir)"
  for state in off on; do
    [ "$state" = off ] || mkdir -p "$(host_dir)"
    out=$("$E" host --json 2>&1) || { fail "host --json exited non-zero: $out"; return; }
    key=$(printf '%s' "$out" | jq -r 'keys | join(" ")' 2>&1)
    [ "$key" = host ] || { fail "host --json has keys '$key', not host alone: $out"; return; }
    case $entry in *"value: (got) => got?.$key,"*) ;; *) fail "the host entry's value() does not read .$key from host --json: $entry" ;; esac
    [ "$(printf '%s' "$out" | jq -r '.host')" = "$state" ] || fail "host --json did not say $state: $out"
    case $entry in
      *"{ is: \"$state\", label: \"$state\", set: [\"host\", \"$state\"] },"*) ;;
      *) fail "the host entry has no value whose is is \"$state\", what host --json says, labelled $state and set with host $state: $entry" ;;
    esac
  done
}

# The channel row marks what `channel --json` says: its value() reads the
# channel from that JSON, and the value whose `is` is what it prints, release
# with no file and then next, is the one labelled so and set with the command
# of that name. A click on a value runs that command, and `ocnus channel` then
# says the same as the row marks: release, next once it is set, and release
# again. The row is named Update channel, its chip Channel.
case_agent_settings_channel_row_marks_what_channel_json_says() {
  local entry out state line
  entry=$(setting_entry channel)
  [ -n "$entry" ] || { fail "main.js's SETTINGS has no channel entry"; return; }
  case $entry in *'name: "Update channel",'*'chip: "Channel",'*) ;; *) fail "the channel entry is not named Update channel, with the chip Channel: $entry" ;; esac
  case $entry in *'read: ["channel", "--json"],'*'value: (got) => got?.channel,'*) ;;
    *) fail "the channel entry does not read .channel from channel --json: $entry" ;; esac
  for state in release next release; do
    if [ -e "$(settings)" ]; then
      "$E" channel "$state" >/dev/null || { fail "channel $state exited non-zero"; return; }
    fi
    out=$("$E" channel --json 2>&1) || { fail "channel --json exited non-zero: $out"; return; }
    [ "$(printf '%s' "$out" | jq -r '.channel')" = "$state" ] || fail "channel --json did not say $state: $out"
    case $("$E" channel 2>&1) in "The channel is $state:"*) ;; *) fail "channel did not say $state, as the row marks: $("$E" channel 2>&1)" ;; esac
    line=$(printf '%s\n' "$entry" | grep -F "{ is: \"$state\", label: \"$state\",")
    case $line in *"set: [\"channel\", \"$state\"] },") ;;
      *) fail "the channel entry has no value whose is is \"$state\", what channel --json says, labelled $state and set with channel $state: $entry" ;; esac
    # The first pass reads the default, with no file; the next ones set it.
    [ -e "$(settings)" ] || settings_made
  done
  # The last setting in the popup, and the last chip on the strip.
  [ "$(awk '/^const SETTINGS = \[/{ on = 1; next } on && /^\];/{ exit } on && /^    key: "/{ k = $0 } END { print k }' "$ROOT/herdr/mods/agent-settings/main.js")" = '    key: "channel",' ] ||
    fail "the channel is not the last entry of SETTINGS"
}

# The Rebuild approval row comes right after the Breakdown approval row, and
# its chip, Rebuild, right after the Breakdown chip. It reads the same
# `approval --json` as the breakdown approval, and its value() takes
# .approval.rebuild from it, so the row marks on with no file, as `ocnus
# approval` says. Each of its values, run as the popup and the chip run it,
# sets the rebuild approval with `approval --rebuild`: after off, and after
# on again, the row marks what `ocnus approval` says, and the breakdown
# approval, turned off first, is still off. Its name says on hover that the
# review step asks before it sends the work back a second and a third time,
# and that off, it still asks before a fourth.
case_agent_settings_rebuild_row_marks_what_approval_json_says() {
  local entry keys hint step out run marked args
  [ -n "$NODE" ] || { fail "there is no node on the PATH the tests started with, and it takes one to run the rebuild entry"; return; }
  entry=$(setting_entry rebuild)
  [ -n "$entry" ] || { fail "main.js's SETTINGS has no rebuild entry"; return; }
  case $entry in *'name: "Rebuild approval",'*'chip: "Rebuild",'*) ;; *) fail "the rebuild entry is not named Rebuild approval, with the chip Rebuild: $entry" ;; esac
  case $entry in *'read: ["approval", "--json"],'*'value: (got) => got?.approval?.rebuild,'*) ;;
    *) fail "the rebuild entry does not read .approval.rebuild from approval --json: $entry" ;; esac
  keys=$(awk '/^const SETTINGS = \[/{ on = 1; next } on && /^\];/{ exit } on && /^    key: "/{ sub(/^    key: "/, ""); sub(/",$/, ""); print }' "$AGENT_SETTINGS/main.js" | tr '\n' ' ')
  case " $keys" in *" approval rebuild "*) ;; *) fail "the rebuild entry does not come right after the approval entry in SETTINGS: $keys" ;; esac
  hint=$(printf '%s\n' "$entry" | sed -n 's/^ *hint: "\(.*\)",$/\1/p')
  case $hint in *"a second and a third time"*"fourth"*) ;; *) fail "the rebuild entry's hint does not say it asks before a second and a third send-back, and still before a fourth: $hint" ;; esac
  # The entry as JavaScript, which node runs: from its key to the line
  # before the one that closes it, in braces of its own.
  run=$(printf '%s\n' "const e = {" "$(sed '$d' <<<"$entry")" "};")
  for step in read off on; do
    if [ "$step" != read ]; then
      args=$(printf '%s\n' "$run" "console.log(e.values.find((v) => v.label === \"$step\").set.join(\" \"));" | "$NODE" --input-type=module 2>&1) ||
        { fail "could not take the rebuild entry's $step: $args"; return; }
      # shellcheck disable=SC2086
      out=$("$E" $args 2>&1) || { fail "$args exited non-zero: $out"; return; }
    fi
    out=$("$E" approval --json 2>&1) || { fail "approval --json exited non-zero: $out"; return; }
    marked=$(printf '%s\n' "$run" "const got = e.value($out);" \
      'console.log(e.values.filter((v) => v.is === got).map((v) => v.label).join(" ") || "none");' | "$NODE" --input-type=module 2>&1) ||
      { fail "could not run the rebuild entry's value(): $marked"; return; }
    if [ "$step" = read ]; then
      [ ! -e "$(settings)" ] || fail "reading the approvals made the settings file"
      [ "$marked" = on ] || fail "with no settings file, the row marks $marked, not on, from: $out"
      approval_says on on
      # The breakdown approval is off from here, and stays so.
      "$E" approval --breakdown off >/dev/null || { fail "could not turn the breakdown approval off to start from"; return; }
    else
      [ "$marked" = "$step" ] || fail "after $args, the row marks $marked, not $step, from: $out"
      approval_says off "$step"
    fi
  done
}

# The host row's name says, on hover, that turning recording off deletes
# every reading, since `host off` deletes the host folder.
case_agent_settings_host_row_warns_off_deletes_every_reading() {
  local entry hint
  entry=$(setting_entry host)
  [ -n "$entry" ] || { fail "main.js's SETTINGS has no host entry"; return; }
  hint=$(printf '%s\n' "$entry" | sed -n 's/^ *hint: "\(.*\)",$/\1/p')
  [ -n "$hint" ] || { fail "the host entry has no hint: $entry"; return; }
  case $hint in *[Tt]urning\ it\ off\ deletes\ every\ reading*) ;; *) fail "the host entry's hint does not say turning it off deletes every reading: $hint" ;; esac
  case $entry in *'name: "Host recording",'*) ;; *) fail "the host entry is not named Host recording: $entry" ;; esac
}

# The popup is tall enough for every row without scrolling: HEIGHT counts
# the header, a row for each profile in SAMPLE, one for each entry of
# SETTINGS and one for each of the spaces it is given room for, and a 1px
# gap between each two of the body's children, which are those rows but the
# header, the divider and the line of error (see
# case_agent_settings_popup_fits_the_spaces).
case_agent_settings_popup_fits_every_row() {
  local f=$ROOT/herdr/mods/agent-settings/main.js profiles settings rows want
  [ -f "$f" ] || { fail "there is no herdr/mods/agent-settings/main.js"; return; }
  profiles=$(awk '/^const SAMPLE = /{ on = 1 } on && /^  profiles: \[/{ p = 1; next } p && /^  \],/{ exit } p && /^    \{ name: "/{ n++ } END { print n + 0 }' "$f")
  settings=$(awk '/^const SETTINGS = \[/{ on = 1; next } on && /^\];/{ exit } on && /^    key: "/{ n++ } END { print n + 0 }' "$f")
  [ "$profiles" -gt 0 ] && [ "$settings" -gt 0 ] || { fail "could not count SAMPLE's profiles ($profiles) or SETTINGS ($settings)"; return; }
  rows=$((1 + profiles + settings))
  want="const HEIGHT = (spaces) => ($rows + spaces) * ROW + DIVIDER + ($rows + spaces) * 1 + ERROR_LINE + 2 * 4;"
  grep -qxF -- "$want" "$f" || fail "HEIGHT does not count $rows rows, $profiles profiles and $settings settings with the header, and their gaps: want '$want', have '$(grep '^const HEIGHT' "$f")'"
}

# The button is a cog, not the word "Agents": an SVG of the mod's own, with
# a tooltip and a label for a screen reader saying it opens ocnus's
# settings. The popup is titled as the mod is.
case_agent_settings_button_is_a_cog() {
  local dir=$ROOT/herdr/mods/agent-settings
  [ -f "$dir/main.js" ] || { fail "there is no herdr/mods/agent-settings/main.js"; return; }
  local button
  button=$(awk '/^  button\(\) \{/{ on = 1 } on { print } on && /^  }/{ exit }' "$dir/main.js")
  [ -n "$button" ] || { fail "main.js has no button()"; return; }
  case $button in *'svg("mods/agent-settings/cog.svg")'*) ;; *) fail "button() does not draw mods/agent-settings/cog.svg: $button" ;; esac
  case $button in *'.tooltip("'*"ocnus's settings"*) ;; *) fail "button()'s tooltip does not say it opens ocnus's settings: $button" ;; esac
  case $button in *'.accessibility_label("'*"ocnus's settings"*) ;; *) fail "button() has no accessibility_label naming ocnus's settings: $button" ;; esac
  local code
  code=$(awk '/^const SAMPLE = /{ skip = 1 } !skip && !/^ *\/\//{ print } skip && /^};/{ skip = 0 }' "$dir/main.js")
  case $code in *'"Agents"'*) fail "main.js still draws the word \"Agents\"" ;; esac
  [ -f "$dir/cog.svg" ] || { fail "there is no herdr/mods/agent-settings/cog.svg"; return; }
  grep -q '<svg ' "$dir/cog.svg" && grep -q 'currentColor' "$dir/cog.svg" ||
    fail "cog.svg is not an SVG drawn in currentColor: $(cat "$dir/cog.svg")"
  jq -e '.title == "Ocnus settings"' "$dir/mod.json" >/dev/null 2>&1 ||
    fail "mod.json is not titled Ocnus settings: $(cat "$dir/mod.json" 2>&1)"
  grep -qF '"Ocnus settings"' "$dir/main.js" || fail "the popup's header does not read Ocnus settings"
}

# --- the strip on vibe ------------------------------------------------------

# The settings mod's strip, vibe's banner strip right of the Ocnus banner,
# which shows a row for each profile where it has room. Which face it shows
# is worked out in fit.js, which imports nothing, so node runs it here. What
# main.js draws is read from its source, since only Herdr can run it.
AGENT_SETTINGS=$ROOT/herdr/mods/agent-settings

# node, which runs fit.js: the binary of the one on the PATH the run starts
# with, as test/memory.sh finds it, since setup narrows the PATH to /usr/bin
# and /bin. Empty when there is no node.
NODE=$(node -p 'process.execPath' 2>/dev/null) || NODE=

# strip_fit_js <checks>: what node prints for the checks, which are
# JavaScript run after the settings mod's fit.js as one module, so they call
# what it exports by name. vibe.json is in them as layout. Fails, saying why,
# when there is no node or no fit.js.
strip_fit_js() {
  [ -n "$NODE" ] ||
    { echo "there is no node on the PATH the tests started with, and it takes one to run fit.js"; return 1; }
  [ -f "$AGENT_SETTINGS/fit.js" ] || { echo "there is no herdr/mods/agent-settings/fit.js"; return 1; }
  {
    cat "$AGENT_SETTINGS/fit.js"
    printf '\n%s\n%s\n' 'const layout = JSON.parse(process.env.FIT_LAYOUT);' "$1"
  } | FIT_LAYOUT=$(cat "$ROOT/herdr/layouts/vibe.json") "$NODE" --input-type=module 2>&1
}

# The function $2 of the mod's main.js, from its first line, which reads $1,
# to the line that closes it, without the lines that are comments.
settings_function() {
  awk -v head="$1" 'index($0, head) == 1 { on = 1 } on && !/^ *\/\// { print } on && /^  }$/ { exit }' "$AGENT_SETTINGS/main.js"
}

# The strip shows the rows and the cog where it has room for them, and the
# cog alone where it has not: medium from the least width medium needs, and
# narrow below it, so that a column dragged wider or narrower steps up or
# down there, and only there. What medium needs is the sum of what the strip
# draws: the line after the banner and 8px after it, each row's name, model
# and effort, 62, 112 and 70px with 6px between, 8px, the cog's 44px and the
# 10px after it, 327px. With vibe's 190px banner, the right column shows the
# rows from 517px. Narrow needs the cog and the room after it. A width not
# known yet is narrow. The five rows, 20px with 2px between, are 108px,
# which fits the strip's 121px less the line under it. Wide, the chips'
# face, comes after medium, from the width the case after this one checks.
case_agent_settings_strip_fits_its_width() {
  local out want
  out=$(strip_fit_js '
    const s = STRIP;
    console.log(JSON.stringify(s));
    const sum = s.line + s.margin + s.name + s.gap + s.model + s.gap + s.effort + s.margin + s.cog + s.end;
    console.log(need("medium"), need("medium") === sum, need("narrow"), need("narrow") === s.cog + s.end, need("bigger"));
    console.log(face(need("medium")), face(need("medium") - 0.5), face(need("narrow")), face(0), face(null), face(undefined), face(NaN), face(need("wide") - 0.5));
    let last = 0, steps = [];
    for (let w = 0; w <= 1200; w += 0.5) {
      const at = FACES.indexOf(face(w));
      if (at < last) steps.push(`down at ${w}`);
      if (at > last) steps.push(`${face(w)} at ${w}`);
      last = at;
    }
    console.log(steps.join(" "));
    const nodes = (n) => [n, ...(n.children ?? []).flatMap(nodes)];
    const banner = nodes(layout).find((n) => n.id === "ocnus-banner");
    console.log(tall(5), tall(5) <= 121 - 1, tall(1), tall(0), banner.size.px + need("medium"));') ||
    { fail "$out"; return; }
  want='{"line":1,"margin":8,"row":20,"rowGap":2,"name":62,"model":112,"effort":70,"gap":6,"cog":44,"end":10,"chip":88,"chipRow":24,"chipGap":4,"columns":3,"chipRows":4,"chipBorder":1,"chipPad":3,"chipInGap":2,"valuePad":2}
327 true 54 true Infinity
medium narrow narrow narrow narrow narrow narrow medium
medium at 327 wide at 564
108 true 20 0 517'
  [ "$out" = "$want" ] || fail "fit.js does not pick the strip's face as it should (< is wanted, > is what it gave):
$(diff <(printf '%s\n' "$want") <(printf '%s\n' "$out"))"
  ! grep -qE '^import |require\(|process\.' <<<"$(grep -v '^ *//' "$AGENT_SETTINGS/fit.js")" ||
    fail "fit.js imports something, or reads the process it runs in, so node cannot run it as Herdr does"
}

# Where the strip has room for the rows and the chips, it shows both, and no
# cog: wide, from the least width wide needs, which is the sum of what it
# draws: medium's line, rows and room around them, a second line with 8px
# after it, the grid of chips, and the 10px at the right end, 564px. The grid
# is 3 columns of 88px chips with 4px between, 272px, and 4 rows of 24px
# with 4px between, 108px, which fits the strip's 121px less the line under
# it. Its 12 places hold a chip for each of the settings main.js lists, nine
# today, and the Auto merge chip after them, ten, which 3 rows could not
# hold. With vibe's 190px banner,
# the right column shows the chips from 754px, which is about the 750px
# LAB-313 asks for.
case_agent_settings_strip_wide_fits_its_width() {
  local count out want
  count=$(awk '/^const SETTINGS = \[/{ on = 1; next } on && /^\];/{ exit } on && /^    key: "/{ n++ } END { print n + 1 }' "$AGENT_SETTINGS/main.js")
  out=$(strip_fit_js "
    const s = STRIP, count = $count;
    const grid = s.columns * s.chip + (s.columns - 1) * s.chipGap;
    const high = s.chipRows * s.chipRow + (s.chipRows - 1) * s.chipGap;
    const sum = s.line + s.margin + ROWS + s.margin + s.line + s.margin + grid + s.end;
    console.log(GRID, GRID === grid, GRID_TALL, GRID_TALL === high, GRID_TALL <= 121 - 1);
    console.log(need('wide'), need('wide') === sum, need('wide') > need('medium'));
    console.log(face(need('wide')), face(need('wide') - 0.5), face(need('wide') + 1000));
    console.log(count, s.columns * s.chipRows >= count, s.columns * (s.chipRows - 1) < count);
    const nodes = (n) => [n, ...(n.children ?? []).flatMap(nodes)];
    const banner = nodes(layout).find((n) => n.id === 'ocnus-banner');
    console.log(banner.size.px + need('wide'));") ||
    { fail "$out"; return; }
  want='272 true 108 true true
564 true true
wide medium wide
10 true true
754'
  [ "$out" = "$want" ] || fail "fit.js does not fit the chips as it should (< is wanted, > is what it gave):
$(diff <(printf '%s\n' "$want") <(printf '%s\n' "$out"))"
}

# Each chip's name shows whole beside the widest value it shows, in the room
# fit.js's chipName() leaves it: the chip's 88px, less its 1px border and 3px
# padding at each end, the 2px after the name, and the value with 2px each
# side. The widths are Geist's at 11px, which Herdr draws mods in, from the
# advance widths of npm's geist 1.10.0, without kerning, which only narrows
# them: Breakdown, the longest name, beside off is the closest. The table has
# a row for each chip, SETTINGS' and Merge, and chip() and mergeChipOf() draw
# with fit.js's sizes, at 11px.
case_agent_settings_strip_chip_names_show_whole() {
  local names out want part head
  names=$(awk '/^const SETTINGS = \[/{ on = 1; next } on && /^\];/{ exit } on && /^    chip: "/{ sub(/^    chip: "/, ""); sub(/",$/, ""); print }' "$AGENT_SETTINGS/main.js" | tr '\n' ' ')
  out=$(strip_fit_js '
    const rows = [
      ["Breakdown", 58.62, "off", 14.99],
      ["Rebuild", 38.6, "off", 14.99],
      ["Chain", 29.26, "off", 14.99],
      ["Archiving", 48.1, "off", 14.99],
      ["Tests", 28.0, "queue", 31.54],
      ["Billing", 31.65, "sub", 18.59],
      ["Stacking", 45.52, "off", 14.99],
      ["Host", 24.18, "off", 14.99],
      ["Channel", 42.08, "next", 23.31],
      ["Merge", 32.69, "12/12", 27.35],
    ];
    console.log(rows.map((r) => r[0]).join(" "));
    for (const [name, width, value, beside] of rows) {
      console.log(name, value, width <= chipName(beside) ? "whole" : `cut: ${width}px in ${chipName(beside)}px`);
    }') || { fail "$out"; return; }
  want="${names}Merge
Breakdown off whole
Rebuild off whole
Chain off whole
Archiving off whole
Tests queue whole
Billing sub whole
Stacking off whole
Host off whole
Channel next whole
Merge 12/12 whole"
  [ "$out" = "$want" ] || fail "a chip's name does not show whole beside its value, or the table does not have a row for each chip in order (< is wanted, > is what it gave):
$(diff <(printf '%s\n' "$want") <(printf '%s\n' "$out"))"
  for head in '  chip(setting, current, busy, key, t) {' '  mergeChipOf(merge, s, key, t) {'; do
    part=$(settings_function "$head")
    for want in '.w(STRIP.chip).h(STRIP.chipRow).flex_none().px(STRIP.chipPad).gap(STRIP.chipInGap)' \
      '.border_1()' '.text_size(11)' '.child(div().flex_none().px(STRIP.valuePad)'; do
      case $part in *"$want"*) ;; *) fail "${head#  } does not have: $want" ;; esac
    done
  done
}

# vibe gives the mod props { strip: true }, and the strip draws the face
# fit.js gives for its width, which it measures on its root: Herdr gives it
# in window px, which the zoom turns into the layout's. On medium, the cog
# opens the popup with the settings alone, which has no profile rows and is
# shorter; on narrow, as on default, it opens the whole popup, at its whole
# height. Both have room for the spaces' rows too (see
# case_agent_settings_popup_fits_the_spaces). The popup's header has no hint
# of a profile's columns over the settings alone, or over the spaces alone.
case_agent_settings_strip_picks_its_face() {
  local f=$AGENT_SETTINGS/main.js part want from
  [ -f "$f" ] || { fail "there is no herdr/mods/agent-settings/main.js"; return; }
  from=$(grep -v '^ *//' "$f" | sed -n 's/^import .* from "\(.*\)";$/\1/p' | LC_ALL=C sort | tr '\n' ' ')
  [ "$from" = './fit.js ./spaces.js gpui-base gpui-kit herdr ' ] ||
    fail "main.js imports from something other than Herdr's modules, fit.js and spaces.js: $from"
  part=$(settings_function '  render() {')
  case $part in *'if (given.menu) return this.menu(this, "menu");'*'if (given.strip) return this.strip({ list: this.list, values: this.values, busy: this.changing, error: this.unlisted, spaces: this.spaces }, face(this.width), "strip");'*'return this.bar();'*) ;;
    *) fail "render() does not draw the popup for props.menu, the strip at the face its width gives for props.strip, and the tab bar's button otherwise: $part" ;; esac
  part=$(settings_function '  strip(s, shown, key) {')
  [ -n "$part" ] || { fail "main.js has no strip(s, shown, key)"; return; }
  for want in '.on_size_change((size, cx) => {' 'const width = size.width / (Number(settings().zoom) || 1);' \
    'if (face(width) !== was) cx.notify();' '.when(!wide, (el) => el.child(this.button()));' '.bg(t.chrome).border_b(1).border_color(t.border)'; do
    case $part in *"$want"*) ;; *) fail "strip() does not have: $want" ;; esac
  done
  part=$(settings_function '  popup() {')
  case $part in *'if (props()?.strip && face(this.width) === "medium") {'*'height: SETTINGS_HEIGHT(spaces), props: { menu: true, only: "settings" } };'*'height: HEIGHT(spaces), props: { menu: true } };'*) ;;
    *) fail "popup() does not open the settings alone on a medium strip, and the whole popup at HEIGHT otherwise: $part" ;; esac
  grep -qF '.on_click(() => openOverlay(this.popup()))' <<<"$(settings_function '  button() {')" ||
    fail "the cog does not open the popup popup() gives"
  grep -qF 'const SETTINGS_HEIGHT = (spaces) => (1 + SETTINGS.length + spaces) * ROW + (SETTINGS.length + spaces) * 1 + ERROR_LINE + 2 * 4;' "$f" ||
    fail "the popup with the settings alone is not as tall as its header and its rows"
  part=$(settings_function '  menu(s, key) {')
  case $part in *'const alone = s.only === "settings";'*'if (!alone && !merges) {'*'items.push(this.row(p, s.busy, key, t));'*'}'*'this.settingRow('*) ;;
    *) fail "menu() does not leave the profile rows out of the settings alone: $part" ;; esac
  case $part in *'picked || alone || merges ? "" : "model · effort"'*) ;; *) fail "menu()'s header hints at a profile's columns over the settings alone" ;; esac
  grep -qF 'this.only = given.menu && (given.only === "settings" || given.only === "automerge") ? given.only : null;' "$f" ||
    fail "init() does not take only from the popup's props"
}

# The strip has a row for each profile ocnus lists, in its order, and names
# none itself: 20px tall with 2px between them, the name, which says on
# hover what starts on it, as in the popup, then the model and the effort.
# A click on either opens the popup at the pointer with its choices, which
# the popup reads with `profile ls --json` and sets with `profile set`, as it
# does from its own rows. A pick closes it, and a refusal shows in it, in
# ocnus's words, with the choices still there. Each change, from any copy,
# adds one to a shared value, and the strip reads again when it sees a new
# one, and every 30 seconds while the window can be seen, so it and `ocnus
# profile ls` agree. When ocnus cannot read the profiles, what it said is in
# place of the rows, on one line.
case_agent_settings_strip_rows_set_a_profile() {
  local f=$AGENT_SETTINGS/main.js part want
  [ -f "$f" ] || { fail "there is no herdr/mods/agent-settings/main.js"; return; }
  part=$(settings_function '  strip(s, shown, key) {')
  for want in 'const profiles = s.list?.profiles ?? [];' \
    'v_flex().w(ROWS).flex_none().gap(STRIP.rowGap).children(profiles.map((p) => this.stripRow(p, key, t)))' \
    '.truncate().text_color(t.blocked).tooltip(s.error).child(line);' 'const line = s.error.split("\n").join(" ");'; do
    case $part in *"$want"*) ;; *) fail "strip() does not have: $want" ;; esac
  done
  part=$(settings_function '  stripRow(p, key, t) {')
  [ -n "$part" ] || { fail "main.js has no stripRow(p, key, t)"; return; }
  for want in '.h(STRIP.row).flex_none().gap(STRIP.gap)' '.w(STRIP.name)' '.tooltip(p.for ? `Runs ${p.for}` : p.name)' \
    'this.box(p, "model", STRIP.model, STRIP.row, false, key, t, () => this.pick(p, "model"))' \
    'this.box(p, "effort", STRIP.effort, STRIP.row, false, key, t, () => this.pick(p, "effort"))'; do
    case $part in *"$want"*) ;; *) fail "stripRow() does not have: $want" ;; esac
  done
  grep -qF '.tooltip(p.for ? `Runs ${p.for}` : p.name)' <<<"$(settings_function '  row(p, busy, key, t) {')" ||
    fail "the popup's row no longer has the hover text the strip's row repeats"
  part=$(settings_function '  pick(p, field) {')
  case $part in *'mod: "agent-settings", kind: "popup"'*'props: { menu: true, picking: { profile: p.name, field } },'*) ;;
    *) fail "pick() does not open the popup with the choices for the value clicked: $part" ;; esac
  case $part in *'at:'*) fail "pick() opens the popup somewhere other than at the pointer: $part" ;; esac
  part=$(settings_function '  set(profile, field, value, cx) {')
  for want in 'if (!this.picker) this.picking = null;' 'if (this.picker && !this.busy) closeOverlay(this.overlay);' \
    'if (!failed) this.changed();' 'if (!failed && this.picker) {' 'closeOverlay(this.overlay);' 'this.error = failed ?? unread;'; do
    case $part in *"$want"*) ;; *) fail "set() does not have: $want" ;; esac
  done
  grep -qF 'if (!failed) this.changed();' <<<"$(settings_function '  toggle(setting, to, cx) {')" ||
    fail "toggle() does not tell the other copies of a change"
  grep -qF '.when(Boolean(picked) && !s.picker, ' <<<"$(settings_function '  menu(s, key) {')" ||
    fail "the popup the strip opens for one value has a way back to a list it does not show"
  for want in 'const STAMP = "agent-settings";' 'const LOOK_MS = 1000;' 'const READ_MS = 30000;' \
    'setShared(STAMP, (Number(shared(STAMP)) || 0) + 1);' 'cx.timer.every(LOOK_MS, (cx) => this.look(cx));' \
    'if (this.busy || window()?.visible === false) return;' \
    'if (stamp === this.seen && Date.now() - this.readAt < READ_MS) return;' \
    'this.unlisted = profiles.error ?? null;' \
    'this.picker = Boolean(pick?.profile);'; do
    grep -qF -- "$want" "$f" || fail "main.js does not have: $want"
  done
}

# On wide, the strip has a chip for each setting, in SETTINGS' order, in
# rows of three: Breakdown, Rebuild, Chain, Archiving, Tests, Billing,
# Stacking, Host and Channel, each with its short name, and no cog after them, since every
# setting is in the strip. A chip shows the value its setting is set to, in
# a label of five letters at most, the short one where its label is longer,
# and says what it does on hover, with the setting's hint, as the popup's
# row does. A click calls toggle() with its other value, which runs its
# command and reads everything again, so the chip shows what ocnus says.
case_agent_settings_strip_chips_flip_a_setting() {
  local f=$AGENT_SETTINGS/main.js names long part want
  [ -f "$f" ] || { fail "there is no herdr/mods/agent-settings/main.js"; return; }
  names=$(awk '/^const SETTINGS = \[/{ on = 1; next } on && /^\];/{ exit } on && /^    chip: "/{ sub(/^    chip: "/, ""); sub(/",$/, ""); print }' "$f" | tr '\n' ' ')
  [ "$names" = 'Breakdown Rebuild Chain Archiving Tests Billing Stacking Host Channel ' ] ||
    fail "SETTINGS' entries do not have the chip names Breakdown, Rebuild, Chain, Archiving, Tests, Billing, Stacking, Host and Channel, in that order: $names"
  long=$(awk '/^const SETTINGS = \[/{ on = 1; next } on && /^\];/{ exit }
    on && /^      \{ is: / {
      shown = $0
      if (shown ~ /short: "/) { sub(/.*short: "/, "", shown) } else { sub(/.*label: "/, "", shown) }
      sub(/".*/, "", shown)
      if (length(shown) > 5) print shown
    }' "$f")
  [ -z "$long" ] || fail "a value a chip shows is longer than five letters: $long"
  for want in '{ is: "subscription", label: "subscription", short: "sub",' '{ is: "api", label: "API key", short: "API",' \
    '{ is: "release", label: "release", short: "rel",' '{ is: "next", label: "next", set:'; do
    grep -qF -- "$want" "$f" || fail "SETTINGS does not have: $want"
  done
  part=$(settings_function '  chip(setting, current, busy, key, t) {')
  [ -n "$part" ] || { fail "main.js has no chip(setting, current, busy, key, t)"; return; }
  for want in '.w(STRIP.chip).h(STRIP.chipRow).flex_none()' '.tooltip(setting.hint)' \
    'const now = setting.values.find((v) => v.is === current);' \
    'const other = setting.values.find((v) => v.is !== current);' \
    '.on_click((_e, cx) => this.toggle(setting, other, cx))' '.child(setting.chip)' 'now.short ?? now.label'; do
    case $part in *"$want"*) ;; *) fail "chip() does not have: $want" ;; esac
  done
  part=$(settings_function '  grid(s, key, t) {')
  [ -n "$part" ] || { fail "main.js has no grid(s, key, t)"; return; }
  for want in 'SETTINGS.map((setting) => this.chip(setting, s.values?.[setting.key], s.busy, key, t))' \
    '.w(GRID).h(GRID_TALL).flex_none().gap(STRIP.chipGap)' 'chips.slice(i * STRIP.columns, (i + 1) * STRIP.columns)'; do
    case $part in *"$want"*) ;; *) fail "grid() does not have: $want" ;; esac
  done
  part=$(settings_function '  strip(s, shown, key) {')
  for want in 'const wide = shown === "wide";' '.when(medium || wide, (el) => el' \
    '.child(div().w(STRIP.line).h(GRID_TALL).flex_none().bg(t.border))' '.child(this.grid(s, key, t)))' \
    '.when(!wide, (el) => el.child(this.button()));'; do
    case $part in *"$want"*) ;; *) fail "strip() does not have: $want" ;; esac
  done
  [ "$(grep -c 'this.button()' <<<"$part")" = 1 ] || fail "strip() draws the cog other than on a face that is not wide: $part"
  part=$(settings_function '  toggle(setting, to, cx) {')
  for want in 'this.changing = true;' 'this.changing = false;'; do
    case $part in *"$want"*) ;; *) fail "toggle() does not have: $want" ;; esac
  done
}

# What ocnus refuses from a chip shows in its words, in a notification,
# since the strip has no room for the popup's line of error: toggle() posts
# what failure() made of it, or that ocnus could not run, on the strip. A
# setting ocnus could not read shows "—", dimmed, with no click, and a
# check draws it so, on a wide strip with the rebuild approval and the tests
# setting unread and the spaces unlisted, and on a wide strip with no space, as it was before them.
case_agent_settings_strip_chip_says_a_refusal() {
  local f=$AGENT_SETTINGS/main.js part want
  [ -f "$f" ] || { fail "there is no herdr/mods/agent-settings/main.js"; return; }
  part=$(settings_function '  toggle(setting, to, cx) {')
  for want in 'if (r.code !== 0) failed = failure(r, `ocnus ${to.set.join(" ")}`);' \
    'if (failed && props()?.strip) notify({ title: "Ocnus settings", body: failed, level: "error" });'; do
    case $part in *"$want"*) ;; *) fail "toggle() does not have: $want" ;; esac
  done
  grep -qE '^import \{[^}]*\bnotify\b[^}]*\} from "herdr";$' "$f" || fail "main.js does not import notify from herdr"
  part=$(settings_function '  chip(setting, current, busy, key, t) {')
  for want in 'const known = Boolean(now);' '.when(busy || !known, (el) => el.opacity(0.5))' \
    '.when(known && !busy, (el) => el.cursor_pointer()' 'known ? now.short ?? now.label : "—"'; do
    case $part in *"$want"*) ;; *) fail "chip() does not have: $want" ;; esac
  done
  [ "$(grep -c 'on_click' <<<"$part")" = 1 ] || fail "chip() has a click outside the one it has when its value is known: $part"
  part=$(settings_function '  render() {')
  for want in 'strip({ list: SAMPLE, values: SAMPLE.values, spaces: [], busy: false, error: null }, "wide", "strip-wide")' \
    'strip({ list: SAMPLE, values: some, spaces: null, busy: false, error: null }, "wide", "strip-unread")'; do
    case $part in *"$want"*) ;; *) fail "render() does not draw for a check: $want" ;; esac
  done
}

# The strip, its rows and its chips, Auto merge's among them, take every
# colour from Herdr's theme, by name, so they read in a light theme and a
# dark one: no colour is written out.
case_agent_settings_strip_takes_theme_colours() {
  local part head bad
  for head in '  strip(s, shown, key) {' '  stripRow(p, key, t) {' '  box(p, field, width, height, busy, key, t, open) {' '  button() {' \
    '  grid(s, key, t) {' '  chip(setting, current, busy, key, t) {' '  mergeChipOf(merge, s, key, t) {'; do
    part=$(settings_function "$head")
    [ -n "$part" ] || { fail "main.js has no ${head#  }"; continue; }
    bad=$(grep -oE "#[0-9a-fA-F]{3,8}\\b|rgba?\\(|hsla?\\(|0x[0-9a-fA-F]+|\\.(bg|text_color|border_color)\\([^t][^)]*\\)" <<<"$part")
    [ -z "$bad" ] || fail "${head#  } writes out a colour, not one of the theme's: $bad"
  done
}

# --- auto merge, in each space ----------------------------------------------

# Auto merge is set for each space, where every other setting of the mod is
# one for the whole machine, so the mod lists the spaces with `space ls
# --json` and makes an entry for each in spaces.js, which imports nothing,
# so node runs it here, as it does fit.js.

# spaces_js <checks>: what node prints for the checks, which are JavaScript
# run after the settings mod's spaces.js as one module, so they call what it
# exports by name. Fails, saying why, when there is no node or no spaces.js.
spaces_js() {
  [ -n "$NODE" ] ||
    { echo "there is no node on the PATH the tests started with, and it takes one to run spaces.js"; return 1; }
  [ -f "$AGENT_SETTINGS/spaces.js" ] || { echo "there is no herdr/mods/agent-settings/spaces.js"; return 1; }
  { cat "$AGENT_SETTINGS/spaces.js"; printf '\n%s\n' "$1"; } | "$NODE" --input-type=module 2>&1
}

# Each space ocnus lists has a row of its own, named by the space, from
# automergeSetting() in spaces.js: it reads the space's auto merge with
# `space automerge <name> --json`, marks the value its value() takes from
# that JSON, and sets a value with `space automerge <name> on` or `off`, its
# key the space's own. Run as the popup runs it, the row and the command
# agree through off, on and off again, and the other space's is left as it
# was. spaces.js imports nothing and reads no process, so node runs it as
# Herdr does.
case_agent_settings_automerge_rows_set_each_space() {
  space_made alpha || return
  space_made beta || return
  local entry want step expect=off args out marked
  entry=$(spaces_js 'const e = automergeSetting("alpha");
    console.log(JSON.stringify({ key: e.key, name: e.name, chip: e.chip, read: e.read,
      values: e.values.map((v) => ({ is: v.is, label: v.label, set: v.set })) }));') || { fail "$entry"; return; }
  want='{"key":"automerge:alpha","name":"Auto merge · alpha","chip":"Merge","read":["space","automerge","alpha","--json"],"values":[{"is":true,"label":"on","set":["space","automerge","alpha","on"]},{"is":false,"label":"off","set":["space","automerge","alpha","off"]}]}'
  [ "$entry" = "$want" ] || { fail "automergeSetting(\"alpha\") is not the row alpha needs:
want $want
have $entry"; return; }
  out=$(spaces_js 'console.log(automergeSetting("alpha").hint)') || { fail "$out"; return; }
  case $out in *alpha*[Oo]ff*) ;; *) fail "the row's hint does not name its space and say what off does: $out" ;; esac
  for step in read on off; do
    if [ "$step" != read ]; then
      args=$(jq -r --arg l "$step" '.values[] | select(.label == $l) | .set | join(" ")' <<<"$entry")
      # shellcheck disable=SC2086
      out=$("$E" $args 2>&1) || { fail "$args exited non-zero: $out"; return; }
      expect=$step
    fi
    args=$(jq -r '.read | join(" ")' <<<"$entry")
    # shellcheck disable=SC2086
    out=$("$E" $args 2>&1) || { fail "$args exited non-zero: $out"; return; }
    marked=$(spaces_js "const e = automergeSetting(\"alpha\"), got = e.value($out);
      console.log(e.values.filter((v) => v.is === got).map((v) => v.label).join(\" \") || \"none\");") ||
      { fail "$marked"; return; }
    [ "$marked" = "$expect" ] || fail "after $step, the row marks $marked, not $expect, from: $out"
    out=$("$E" space automerge alpha 2>&1)
    case $out in "Auto merge is $expect in 'alpha'"*) ;; *) fail "after $step, space automerge alpha does not say $expect, as the row marks: $out" ;; esac
    out=$("$E" space automerge beta --json 2>&1)
    [ "$(jq -r .automerge <<<"$out")" = false ] || fail "after $step in alpha, beta's auto merge is not off, as it was: $out"
  done
  ! grep -qE '^import |require\(|process\.' <<<"$(grep -v '^ *//' "$AGENT_SETTINGS/spaces.js")" ||
    fail "spaces.js imports something, or reads the process it runs in, so node cannot run it as Herdr does"
}

# The popup has room for a row for each space, as it has for each profile
# and setting, so that with one space every row shows without scrolling, as
# before: HEIGHT, and SETTINGS_HEIGHT for the settings alone, take how many
# spaces' rows there is room for, which shownSpaces() gives from how many
# spaces the last read listed: each, up to six, and one before any read.
# Each space adds a row and the 1px gap before it, and with no space they
# are the heights they were before the spaces. Past six, the height stops,
# and the popup's body, which scrolls, holds the rest. The Auto merge popup,
# MERGE_HEIGHT, is the header and the spaces' rows. popup() sizes the popup
# from the count every copy that reads keeps in a shared value, which it
# sets only when the count changes, since a change redraws every mod.
case_agent_settings_popup_fits_the_spaces() {
  local f=$AGENT_SETTINGS/main.js consts settings profiles rows out want part
  [ -f "$f" ] || { fail "there is no herdr/mods/agent-settings/main.js"; return; }
  consts=$(grep -E '^const (ROW|DIVIDER|ERROR_LINE|HEIGHT|SETTINGS_HEIGHT|MERGE_HEIGHT) = ' "$f")
  settings=$(awk '/^const SETTINGS = \[/{ on = 1; next } on && /^\];/{ exit } on && /^    key: "/{ n++ } END { print n + 0 }' "$f")
  profiles=$(awk '/^const SAMPLE = /{ on = 1 } on && /^  profiles: \[/{ p = 1; next } p && /^  \],/{ exit } p && /^    \{ name: "/{ n++ } END { print n + 0 }' "$f")
  rows=$((1 + profiles + settings))
  out=$(spaces_js "const SETTINGS = { length: $settings };
$consts
    const before = $rows * ROW + DIVIDER + $rows * 1 + ERROR_LINE + 2 * 4;
    const alone = (1 + SETTINGS.length) * ROW + SETTINGS.length * 1 + ERROR_LINE + 2 * 4;
    console.log(HEIGHT(0) === before, SETTINGS_HEIGHT(0) === alone, ROW + 1);
    for (const n of [0, 1, 3, 6, 20]) {
      const shown = shownSpaces(n);
      console.log(n, shown, HEIGHT(shown) - HEIGHT(0), SETTINGS_HEIGHT(shown) - SETTINGS_HEIGHT(0), MERGE_HEIGHT(shown) - MERGE_HEIGHT(0));
    }
    console.log(shownSpaces(undefined), shownSpaces(null), shownSpaces('x'), SHOWN_SPACES);") || { fail "$out"; return; }
  want='true true 29
0 0 0 0 0
1 1 29 29 29
3 3 87 87 87
6 6 174 174 174
20 6 174 174 174
1 1 1 6'
  [ "$out" = "$want" ] || fail "the popup's heights do not make room for the spaces' rows as they should (< is wanted, > is what it gave):
$(diff <(printf '%s\n' "$want") <(printf '%s\n' "$out"))"
  part=$(settings_function '  popup() {')
  for want in 'const spaces = shownSpaces(shared(SPACES));' 'height: SETTINGS_HEIGHT(spaces), props: { menu: true, only: "settings" } };' \
    'height: HEIGHT(spaces), props: { menu: true } };'; do
    case $part in *"$want"*) ;; *) fail "popup() does not have: $want" ;; esac
  done
  part=$(settings_function '  async read() {')
  for want in 'if (spaces && shared(SPACES) !== spaces.length) setShared(SPACES, spaces.length);'; do
    case $part in *"$want"*) ;; *) fail "read() does not have: $want" ;; esac
  done
  grep -qF 'const SPACES = "agent-settings-spaces";' "$f" || fail "main.js does not keep the count of spaces in the shared value agent-settings-spaces"
  grep -qF '.child(v_flex().id(`${key}-body`).flex_1().min_h(0).gap(1).overflow_y_scrollbar().children(items));' <<<"$(settings_function '  menu(s, key) {')" ||
    fail "the popup's body does not scroll, so the rows of a seventh space and on cannot be reached"
}

# The tenth chip on a wide strip is Auto merge, named Merge, as short as the
# other chips' names, after SETTINGS' nine, which mergeChip() in spaces.js
# works out from each space's value, or from null
# when ocnus could not list the spaces: with one space, on or off, and a
# click sets it to the other, as the Stacking chip does; with several, how
# many have it on, of how many, and a click opens a popup at the pointer
# with a row for each space; with none, no chip, so the strip looks as it
# did. A value ocnus could not read gives "—", not known, so the chip is
# dimmed: with one space, or no list, a click does nothing, and with
# several, it still opens the popup, where the rest can be set and what
# ocnus said shows. A check draws the strip with one space, with three, with
# one of three unread, and with the spaces unlisted, and the Auto merge
# popup, and the whole popup with three spaces, one unread.
case_agent_settings_merge_chip_shows_each_case() {
  local f=$AGENT_SETTINGS/main.js out want part
  [ -f "$f" ] || { fail "there is no herdr/mods/agent-settings/main.js"; return; }
  out=$(spaces_js '
    const cases = [
      ["no space", []],
      ["no list", null],
      ["one on", [{ name: "a", value: true }]],
      ["one off", [{ name: "a", value: false }]],
      ["one unread", [{ name: "a" }]],
      ["three, one on", [{ name: "a", value: true }, { name: "b", value: false }, { name: "c", value: false }]],
      ["three, all on", [{ name: "a", value: true }, { name: "b", value: true }, { name: "c", value: true }]],
      ["two, none on", [{ name: "a", value: false }, { name: "b", value: false }]],
      ["three, one unread", [{ name: "a", value: true }, { name: "b" }, { name: "c", value: false }]],
    ];
    for (const [what, spaces] of cases) {
      const chip = mergeChip(spaces);
      console.log(`${what}: ${chip === null ? "no chip"
        : [chip.chip, chip.shows, chip.known ? "known" : "unknown", chip.click ?? "no-click", chip.to ?? "-", chip.hint ? "hint" : "no-hint"].join(" ")}`);
    }') || { fail "$out"; return; }
  want='no space: no chip
no list: Merge — unknown no-click - hint
one on: Merge on known toggle false hint
one off: Merge off known toggle true hint
one unread: Merge — unknown no-click - hint
three, one on: Merge 1/3 known popup - hint
three, all on: Merge 3/3 known popup - hint
two, none on: Merge 0/2 known popup - hint
three, one unread: Merge — unknown popup - hint'
  [ "$out" = "$want" ] || fail "mergeChip() does not give what the Auto merge chip shows and does (< is wanted, > is what it gave):
$(diff <(printf '%s\n' "$want") <(printf '%s\n' "$out"))"
  part=$(settings_function '  grid(s, key, t) {')
  case $part in *'SETTINGS.map((setting) => this.chip('*'const merge = mergeChip('*'if (merge) chips.push(this.mergeChipOf(merge, s, key, t));'*'const rows = Math.ceil(chips.length / STRIP.columns);'*) ;;
    *) fail "grid() does not put the Auto merge chip after SETTINGS' chips: $part" ;; esac
  part=$(settings_function '  mergeChipOf(merge, s, key, t) {')
  [ -n "$part" ] || { fail "main.js has no mergeChipOf(merge, s, key, t)"; return; }
  for want in '.id(`${key}-chip-automerge`).w(STRIP.chip).h(STRIP.chipRow).flex_none()' '.tooltip(merge.hint)' \
    '.when(s.busy || !merge.known, (el) => el.opacity(0.5))' '.when(Boolean(merge.click) && !s.busy, (el) => el.cursor_pointer()' \
    '.on_click((_e, cx) => this.mergeClick(merge, s.spaces, cx))' '.child(merge.chip)' '.when(merge.known, (el) => el.bg(t.selected))' \
    '.child(merge.shows)'; do
    case $part in *"$want"*) ;; *) fail "mergeChipOf() does not have: $want" ;; esac
  done
  [ "$(grep -c 'on_click' <<<"$part")" = 1 ] || fail "mergeChipOf() has a click outside the one it has when a click can do something: $part"
  part=$(settings_function '  mergeClick(merge, spaces, cx) {')
  [ -n "$part" ] || { fail "main.js has no mergeClick(merge, spaces, cx)"; return; }
  for want in 'if (merge.click === "toggle") {' 'this.toggle(spaces[0], spaces[0].values.find((v) => v.is === merge.to), cx);' \
    'if (merge.click !== "popup") return;' 'mod: "agent-settings", kind: "popup", width: WIDTH, height: MERGE_HEIGHT(shownSpaces(spaces.length)),' \
    'props: { menu: true, only: "automerge" },'; do
    case $part in *"$want"*) ;; *) fail "mergeClick() does not have: $want" ;; esac
  done
  case $part in *'at:'*) fail "mergeClick() opens the popup somewhere other than at the pointer: $part" ;; esac
  part=$(settings_function '  menu(s, key) {')
  for want in 'const merges = s.only === "automerge";' ': merges ? "Auto merge" : "Ocnus settings";' \
    'if (!alone && !merges) {' 'if (!merges) for (const setting of SETTINGS) items.push(this.settingRow(' \
    'for (const setting of s.spaces ?? []) items.push(this.settingRow(setting, s.values?.[setting.key], s.busy, key, t));'; do
    case $part in *"$want"*) ;; *) fail "menu() does not have: $want" ;; esac
  done
  grep -qF 'this.only = given.menu && (given.only === "settings" || given.only === "automerge") ? given.only : null;' "$f" ||
    fail "init() does not take only: automerge from the popup's props"
  part=$(settings_function '  render() {')
  for want in '"wide", "strip-one")' '"wide", "strip-spaces")' '"wide", "strip-space-unread")' \
    'spaces: null, busy: false, error: null }, "wide", "strip-unread")' \
    'spaces: three, error: null, picking: null, busy: false }, "spaces")' \
    'only: "automerge" }, "automerge", MERGE_HEIGHT(3))' \
    'busy: this.changing, error: this.unlisted, spaces: this.spaces }, face(this.width), "strip");'; do
    case $part in *"$want"*) ;; *) fail "render() does not have: $want" ;; esac
  done
}
