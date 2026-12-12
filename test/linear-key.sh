# Tests for the Linear key: saving it with `linear key`, where ocnus takes it
# from, its env file or the environment, what `status` says of it, and
# whether it can change cards. No case reaches Linear: a stand-in curl
# answers from canned files (stub_linear, in helpers/linear.sh). Sourced by
# test/run.sh.

# What the Linear areas share.
# shellcheck source=/dev/null
. "${BASH_SOURCE[0]%/*}/shared/linear.sh"

# What Linear answers when asked who a key belongs to.
VIEWER='{"data":{"viewer":{"id":"u-1","name":"Ada Lovelace"}}}'

# --- saving the key ---------------------------------------------------------

case_linear_key_saves_the_key() {
  stub_linear; linear_answers "$VIEWER"
  printf '%s\n' "$KEY" | "$E" linear key >/dev/null || fail "linear key exited non-zero"
  [ "$(key_in_file)" = "$KEY" ] || fail "the env file holds: $(cat "$(env_file)" 2>&1)"
}

case_linear_key_keeps_the_env_file_private() {
  stub_linear; linear_answers "$VIEWER"
  printf '%s\n' "$KEY" | "$E" linear key >/dev/null
  case $(ls -l "$(env_file)" 2>&1) in
    -rw-------*) ;;
    *) fail "others can read the env file: $(ls -l "$(env_file)" 2>&1)" ;;
  esac
}

# A file that was there before, readable by others, is closed to them too.
case_linear_key_closes_an_env_file_others_could_read() {
  stub_linear; linear_answers "$VIEWER"
  mkdir -p "$HOME/.config/ocnus"
  echo 'OCNUS_HARNESS=codex' > "$(env_file)"; chmod 644 "$(env_file)"
  printf '%s\n' "$KEY" | "$E" linear key >/dev/null
  case $(ls -l "$(env_file)" 2>&1) in
    -rw-------*) ;;
    *) fail "others can still read the env file: $(ls -l "$(env_file)" 2>&1)" ;;
  esac
}

case_linear_key_says_whose_key_it_is() {
  stub_linear; linear_answers "$VIEWER"
  out=$(printf '%s\n' "$KEY" | "$E" linear key) || fail "linear key exited non-zero"
  case $out in *"Ada Lovelace"*) ;; *) fail "did not name the key's owner: $out" ;; esac
}

case_linear_key_never_shows_the_key() {
  stub_linear; linear_answers "$VIEWER"
  out=$(printf '%s\n' "$KEY" | "$E" linear key 2>&1)
  case $out in *"$KEY"*) fail "printed the key: $out" ;; esac
  case $(curl_calls) in *"$KEY"*) fail "passed the key to curl as an argument: $(curl_calls)" ;; esac
}

# The key is checked before it is saved, so curl has to be given it: on
# stdin, where other programs on the machine cannot read it.
case_linear_key_gives_curl_the_key_on_stdin() {
  stub_linear; linear_answers "$VIEWER"
  printf '%s\n' "$KEY" | "$E" linear key >/dev/null
  [ "$(key_given_to_curl)" = "$KEY" ] ||
    fail "curl was not given the key on stdin: $(cat "$TMP/curl-stdin.log" 2>&1)"
}

# The file is the human's: their other lines stay, and the key has one line.
case_linear_key_replaces_the_old_key_and_keeps_the_other_lines() {
  stub_linear; linear_answers "$VIEWER"
  mkdir -p "$HOME/.config/ocnus"
  printf '%s\n' '# mine' 'LINEAR_API_KEY=lin_api_old' 'OCNUS_HARNESS=codex' > "$(env_file)"
  printf '%s\n' "$KEY" | "$E" linear key >/dev/null || fail "linear key exited non-zero"
  want=$(printf '%s\n' '# mine' 'OCNUS_HARNESS=codex' "LINEAR_API_KEY=$KEY")
  [ "$(cat "$(env_file)" 2>&1)" = "$want" ] || fail "the env file holds: $(cat "$(env_file)" 2>&1)"
}

# A key exported in the shell is the one ocnus uses, so saving another
# would change nothing. Say so, or the human is left wondering.
case_linear_key_says_when_an_exported_key_is_used_instead() {
  stub_linear; linear_answers "$VIEWER"
  out=$(printf '%s\n' "$KEY" | LINEAR_API_KEY=lin_api_FromTheShell "$E" linear key 2>&1) ||
    fail "linear key exited non-zero"
  case $out in *"LINEAR_API_KEY"*environment*) ;; *) fail "did not say the exported key is the one used: $out" ;; esac
  case $out in *lin_api_FromTheShell*) fail "printed the exported key: $out" ;; esac
}

# Linear rejects the key: linear key says so, saves nothing and never prints
# the key, and linear read and linear place, with that key saved, say so
# too, never printing it. The skills fall back to the Linear tools on the
# words linear read says, and linear place, with --json, prints nothing on
# stdout, so that the opened agent shows why in the list's place.
case_linear_key_read_and_place_say_linear_rejected_the_key() {
  local cmd
  stub_linear; linear_status 401
  for cmd in key read place; do
    fresh_answers "$REJECTED"
    case $cmd in
      key)
        out=$(printf '%s\n' "$KEY" | "$E" linear key 2>&1) && fail "linear key exited zero for a rejected key"
        case $out in *rejected*) ;; *) fail "linear key did not say Linear rejected the key: $out" ;; esac
        [ ! -e "$(env_file)" ] || fail "linear key saved a rejected key: $(cat "$(env_file)")" ;;
      read)
        saved_key
        out=$("$E" linear read ABC-122 2>&1 </dev/null) && fail "linear read exited zero with a rejected key"
        case $out in *"Linear rejected the key"*) ;; *) fail "linear read did not say Linear rejected the key: $out" ;; esac ;;
      place)
        saved_key
        out=$("$E" linear place ABC-122 --json 2>"$TMP/err" </dev/null) && fail "linear place exited zero with a rejected key"
        [ -z "$out" ] || fail "linear place printed on stdout: $out"
        out=$(cat "$TMP/err")
        case $out in *"Linear rejected the key"*) ;; *) fail "linear place did not say Linear rejected the key: $out" ;; esac ;;
    esac
    case $out in *"$KEY"*) fail "linear $cmd printed the key: $out" ;; esac
  done
}

case_linear_key_keeps_the_old_key_when_the_new_one_is_rejected() {
  stub_linear; linear_answers "$REJECTED"; linear_status 401
  saved_key lin_api_old
  printf '%s\n' "$KEY" | "$E" linear key >/dev/null 2>&1 && fail "exited zero for a rejected key"
  [ "$(key_in_file)" = lin_api_old ] || fail "the env file holds: $(cat "$(env_file)" 2>&1)"
}

case_linear_key_saves_nothing_when_linear_is_out_of_reach() {
  stub_linear; echo 6 > "$TMP/linear/exit"
  out=$(printf '%s\n' "$KEY" | "$E" linear key 2>&1) && fail "exited zero with Linear out of reach"
  case $out in *"reach"*) ;; *) fail "did not say Linear could not be reached: $out" ;; esac
  [ ! -e "$(env_file)" ] || fail "saved a key it could not check: $(cat "$(env_file)")"
}

case_linear_key_refuses_what_is_not_a_key() {
  stub_linear; linear_answers "$VIEWER"
  for k in '' 'two words' 'quote"d' 'back\slash'; do
    printf '%s\n' "$k" | "$E" linear key >/dev/null 2>&1 && fail "accepted the key '$k'"
  done
  [ "$(curl_count)" = 0 ] || fail "asked Linear about something that is not a key: $(curl_calls)"
  [ ! -e "$(env_file)" ] || fail "saved something that is not a key: $(cat "$(env_file)")"
}

# Every command that asks Linear needs curl and jq, and stops in a sentence
# that names the one missing (linear_tools). Each row is the tool, then the
# command and its arguments; each command is given the key on stdin.
case_linear_commands_say_which_tool_is_missing() {
  local path=$PATH row tool cmd out
  listed_demo
  for row in 'jq linear key' 'jq linear section ABC-122 Plan' 'curl linear key' 'curl task ls demo'; do
    tool=${row%% *} cmd=${row#* }
    export PATH=$path
    stub_linear; linear_answers "$VIEWER"
    rm -rf "$TMP/no$tool"
    hide_cmd "$tool"
    # shellcheck disable=SC2086
    out=$(printf '%s\n' "$KEY" | "$E" $cmd 2>&1) && fail "$cmd exited zero without $tool"
    case $out in *"$tool is not installed"*) ;; *) fail "$cmd did not say $tool is missing: $out" ;; esac
    case $out in *"command not found"*) fail "$cmd gave bash's own message: $out" ;; esac
  done
  export PATH=$path
}

# A linked env file is often kept in a dotfiles repo. Replacing the link
# would cut it loose, and writing through it would put the key in that repo,
# so it is left alone, as Claude Code's own file is.
case_linear_key_leaves_a_linked_env_file_alone() {
  stub_linear; linear_answers "$VIEWER"
  mkdir -p "$HOME/.config/ocnus" "$TMP/dotfiles"
  echo 'OCNUS_HARNESS=codex' > "$TMP/dotfiles/env"
  ln -s "$TMP/dotfiles/env" "$(env_file)"
  out=$(printf '%s\n' "$KEY" | "$E" linear key 2>&1) && fail "exited zero for a linked env file"
  is_link_to "$(env_file)" "$TMP/dotfiles/env" || fail "the link was replaced"
  [ "$(cat "$TMP/dotfiles/env")" = 'OCNUS_HARNESS=codex' ] ||
    fail "the file it links to holds: $(cat "$TMP/dotfiles/env")"
  case $out in *link*) ;; *) fail "did not say the env file is a link: $out" ;; esac
  case $out in *"$KEY"*) fail "printed the key: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear before refusing: $(curl_calls)"
}

# A key that cannot be written is not said to be saved, and the old file stays.
case_linear_key_says_when_the_env_file_cannot_be_written() {
  stub_linear; linear_answers "$VIEWER"
  saved_key lin_api_old
  chmod 500 "$HOME/.config/ocnus"
  # As root the folder can still be written, so there is nothing to test.
  if [ -w "$HOME/.config/ocnus" ]; then chmod 700 "$HOME/.config/ocnus"; return; fi
  out=$(printf '%s\n' "$KEY" | "$E" linear key 2>&1) && fail "exited zero with an env file it could not write"
  chmod 700 "$HOME/.config/ocnus"
  case $out in *"could not write"*) ;; *) fail "did not say the file could not be written: $out" ;; esac
  case $out in *Saved*) fail "said the key was saved: $out" ;; esac
  case $out in *"$KEY"*) fail "printed the key: $out" ;; esac
  [ "$(key_in_file)" = lin_api_old ] || fail "the env file holds: $(cat "$(env_file)" 2>&1)"
  for f in "$(env_file)".*; do [ ! -e "$f" ] || fail "left behind: $f"; done
}

# linear key leaves one key line, whichever way the old one was written.
case_linear_key_replaces_a_key_line_written_with_spaces() {
  stub_linear; linear_answers "$VIEWER"
  mkdir -p "$HOME/.config/ocnus"
  printf '%s\n' 'LINEAR_API_KEY = lin_api_old' 'OCNUS_HARNESS=codex' > "$(env_file)"
  printf '%s\n' "$KEY" | "$E" linear key >/dev/null 2>&1 || fail "linear key exited non-zero"
  want=$(printf '%s\n' 'OCNUS_HARNESS=codex' "LINEAR_API_KEY=$KEY")
  [ "$(cat "$(env_file)" 2>&1)" = "$want" ] || fail "the env file holds: $(cat "$(env_file)" 2>&1)"
}

# A key line that starts with the mark some editors put at the start of a file
# is read as the key, so it is replaced too. macOS grep, in a UTF-8 locale,
# misses that mark in a file with a NUL byte in it, so this file has one. grep
# calls such a file binary, and then prints a note in place of its lines: none
# of the file's other lines may be lost for that, nor the note written in.
case_linear_key_replaces_a_key_line_that_starts_with_a_bom() {
  stub_linear; linear_answers "$VIEWER"
  mkdir -p "$HOME/.config/ocnus"
  for locale in C C.UTF-8; do
    printf '\357\273\277LINEAR_API_KEY=lin_api_old\n# a\000b\nOCNUS_HARNESS=codex\n' > "$(env_file)"
    printf '%s\n' "$KEY" | LC_ALL=$locale "$E" linear key >/dev/null 2>&1 ||
      fail "linear key exited non-zero in the $locale locale"
    ! grep -a -q lin_api_old "$(env_file)" || fail "kept the old key in the $locale locale: $(cat -v "$(env_file)")"
    grep -a -q -x 'OCNUS_HARNESS=codex' "$(env_file)" || fail "lost a line in the $locale locale: $(cat -v "$(env_file)")"
    ! grep -a -q 'Binary file' "$(env_file)" ||
      fail "wrote grep's note into the file in the $locale locale: $(cat -v "$(env_file)")"
    [ "$(key_in_file)" = "$KEY" ] || fail "in the $locale locale the env file holds: $(cat -v "$(env_file)")"
  done
}

# GNU Stow links a whole folder into a dotfiles repo when it can, so the env
# file can be a plain file in a git repo, reached through a linked folder. A
# key written there could be committed and pushed, so none is written.
case_linear_key_keeps_the_key_out_of_a_git_repo() {
  stub_linear; linear_answers "$VIEWER"
  mkdir -p "$TMP/dotfiles/ocnus"
  git init -q -b main "$TMP/dotfiles"
  echo 'OCNUS_HARNESS=codex' > "$TMP/dotfiles/ocnus/.env"
  ln -s "$TMP/dotfiles/ocnus" "$HOME/.config/ocnus"
  out=$(printf '%s\n' "$KEY" | "$E" linear key 2>&1) && fail "exited zero for a folder in a git repo"
  [ "$(cat "$TMP/dotfiles/ocnus/.env")" = 'OCNUS_HARNESS=codex' ] ||
    fail "the file in the repo holds: $(cat "$TMP/dotfiles/ocnus/.env")"
  case $out in *"$TMP/dotfiles"*) ;; *) fail "did not name the repo: $out" ;; esac
  case $out in *"LINEAR_API_KEY=<your key>"*) ;; *) fail "did not say how to add the line by hand: $out" ;; esac
  case $out in *"$KEY"*) fail "printed the key: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear before refusing: $(curl_calls)"
}

# ocnus's folder may not be made yet. Made inside a linked folder, it
# would be in the repo that folder is in.
case_linear_key_keeps_the_key_out_of_a_git_repo_it_would_make_its_folder_in() {
  stub_linear; linear_answers "$VIEWER"
  mkdir -p "$TMP/dotfiles/config"
  git init -q -b main "$TMP/dotfiles"
  ln -s "$TMP/dotfiles/config" "$HOME/dots"
  out=$(printf '%s\n' "$KEY" | OCNUS_HOME=$HOME/dots/ocnus "$E" linear key 2>&1) &&
    fail "exited zero for a folder it would make in a git repo"
  [ ! -e "$TMP/dotfiles/config/ocnus" ] ||
    fail "made the folder in the repo: $(ls -A "$TMP/dotfiles/config/ocnus")"
  case $out in *"$TMP/dotfiles"*) ;; *) fail "did not name the repo: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear before refusing: $(curl_calls)"
}

# A folder where the env file should be is not the file. The key would be
# moved into it, and said to be saved.
case_linear_key_writes_nothing_into_a_folder_where_the_env_file_should_be() {
  stub_linear; linear_answers "$VIEWER"
  mkdir -p "$(env_file)"; chmod 755 "$(env_file)"
  out=$(printf '%s\n' "$KEY" | "$E" linear key 2>&1) && fail "exited zero for a folder where the env file should be"
  case $(ls -ld "$(env_file)") in
    drwxr-xr-x*) ;;
    *) fail "changed the folder's permissions: $(ls -ld "$(env_file)")" ;;
  esac
  # So that the folder can be looked in, and cleared away after the case.
  chmod 755 "$(env_file)"
  case $out in *Saved*) fail "said the key was saved: $out" ;; esac
  [ -z "$(ls -A "$(env_file)")" ] || fail "wrote into the folder: $(ls -A "$(env_file)")"
  [ "$(curl_count)" = 0 ] || fail "asked Linear before refusing: $(curl_calls)"
}

# jq 1.6 exits zero for -e when it is given no JSON at all (old_jq, in
# helpers/tools.sh). What jq prints decides, so an answer that names nobody is
# still not Linear's word on the key, an empty one included.
case_linear_key_refuses_an_answer_that_names_no_user_with_an_old_jq() {
  stub_linear; old_jq
  for answer in '' '{"data":null}' '{"data":{"viewer":null}}' '{"data":{}}' '{"data":"hello"}'; do
    linear_answers "$answer"
    printf '%s\n' "$KEY" | "$E" linear key >/dev/null 2>&1 && fail "saved the key on the answer: '$answer'"
  done
  [ ! -e "$(env_file)" ] || fail "saved the key: $(cat "$(env_file)")"
}

# --- where the key comes from: ocnus's env file, or the environment -----

# A key exported in the shell works with no file at all.
case_task_ls_takes_the_key_from_the_environment() {
  listed_demo; rm "$(env_file)"; linear_answers "$ONE_TEAM"
  LINEAR_API_KEY=lin_api_FromTheShell "$E" task ls demo >/dev/null || fail "task ls exited non-zero"
  [ "$(key_given_to_curl)" = lin_api_FromTheShell ] || fail "curl was given the key: $(key_given_to_curl)"
}

# The file is written by hand too, and this is how people write such lines:
# quotes, export, spaces around the line or around the =, a comment after the
# value or on a line of its own, and the mark some editors start a file with.
# Each row is the whole file, so that the mark is at its start.
case_env_file_takes_the_ways_people_write_a_line() {
  local nl=$'\n' bom file
  listed_demo; linear_answers "$ONE_TEAM"
  bom=$(printf '\357\273\277')
  for file in "# my key${nl}LINEAR_API_KEY=\"$KEY\"" "# my key${nl}LINEAR_API_KEY='$KEY'" \
      "# my key${nl}export LINEAR_API_KEY=$KEY" "# my key${nl}  LINEAR_API_KEY=$KEY  " \
      "LINEAR_API_KEY=$KEY # my key" "LINEAR_API_KEY = $KEY" "LINEAR_API_KEY= $KEY" \
      "export LINEAR_API_KEY =\"$KEY\"" "${bom}LINEAR_API_KEY=$KEY"; do
    printf '%s\n' "$file" > "$(env_file)"
    : > "$TMP/curl-stdin.log"
    "$E" task ls demo >/dev/null 2>&1 || fail "task ls exited non-zero for the file: $file"
    [ "$(key_given_to_curl)" = "$KEY" ] || fail "for the file '$file' curl was given: $(key_given_to_curl)"
  done
}

# The file is read, never run.
case_env_file_is_never_run() {
  listed_demo; linear_answers "$ONE_TEAM"
  printf '%s\n' "LINEAR_API_KEY=$KEY" "touch $TMP/ran-a-line" "OCNUS_X=\$(touch $TMP/ran-a-value)" > "$(env_file)"
  "$E" task ls demo >/dev/null 2>&1 || fail "task ls exited non-zero"
  [ ! -e "$TMP/ran-a-line" ] || fail "ran a line of the env file"
  [ ! -e "$TMP/ran-a-value" ] || fail "ran a value in the env file"
}

# Only the variables ocnus reads are taken from the file: a line for
# anything else is skipped. The Linear key from the file is not passed on to
# the programs ocnus starts: it reaches curl on stdin and nowhere else.
# OCNUS_HOME is not taken at all, since it says where the file is.
case_env_file_keeps_its_lines_from_the_programs_ocnus_starts() {
  listed_demo; linear_answers "$ONE_TEAM"
  stand_in "$TMP/bin/curl" <<EOF
#!/usr/bin/env bash
cat >> "$TMP/curl-stdin.log"
printf '%s' "\${NOT_OCNUS:-unset} \${OCNUS_HOME:-unset} \${LINEAR_API_KEY:+set}" > "$TMP/seen-by-curl"
cat "$TMP/linear/1.json"
printf '\n200'
EOF
  printf '%s\n' "LINEAR_API_KEY=$KEY" 'NOT_OCNUS=leaked' "OCNUS_HOME=$TMP/elsewhere" > "$(env_file)"
  "$E" task ls demo >/dev/null 2>&1 || fail "task ls exited non-zero"
  [ "$(key_given_to_curl)" = "$KEY" ] || fail "curl was given the key: $(key_given_to_curl)"
  [ "$(cat "$TMP/seen-by-curl" 2>&1)" = "unset unset " ] ||
    fail "curl saw NOT_OCNUS, OCNUS_HOME and LINEAR_API_KEY as: $(cat "$TMP/seen-by-curl" 2>&1)"
}

# OCNUS_HOME says where the file is, so the file cannot move it.
case_env_file_cannot_move_ocnus_folder() {
  mkdir -p "$HOME/.config/ocnus"
  echo "OCNUS_HOME=$TMP/elsewhere" > "$(env_file)"
  "$E" space new demo >/dev/null || fail "space new exited non-zero"
  [ -d "$P/demo" ] || fail "the space was not made in the usual folder"
  [ ! -e "$TMP/elsewhere" ] || fail "the env file moved ocnus's folder"
}

# A line added at the end of the file, by hand, is the one that counts.
case_env_file_takes_the_last_line_for_a_name() {
  listed_demo; linear_answers "$ONE_TEAM"
  printf '%s\n' 'LINEAR_API_KEY=lin_api_Older' "LINEAR_API_KEY=$KEY" > "$(env_file)"
  "$E" task ls demo >/dev/null 2>&1 || fail "task ls exited non-zero"
  [ "$(key_given_to_curl)" = "$KEY" ] || fail "curl was given: $(key_given_to_curl)"
}

# However many lines the file has for it, an exported key still wins.
case_env_file_lines_never_beat_an_exported_key() {
  listed_demo; linear_answers "$ONE_TEAM"
  printf '%s\n' "LINEAR_API_KEY=$KEY" "LINEAR_API_KEY=$KEY" > "$(env_file)"
  LINEAR_API_KEY=lin_api_FromTheShell "$E" task ls demo >/dev/null 2>&1 || fail "task ls exited non-zero"
  [ "$(key_given_to_curl)" = lin_api_FromTheShell ] || fail "curl was given: $(key_given_to_curl)"
}

# An exported key that is empty counts as none, so the file's key is used.
case_env_file_is_used_when_the_exported_key_is_empty() {
  listed_demo; linear_answers "$ONE_TEAM"
  LINEAR_API_KEY= "$E" task ls demo >/dev/null 2>&1 || fail "task ls exited non-zero"
  [ "$(key_given_to_curl)" = "$KEY" ] || fail "curl was given: $(key_given_to_curl)"
}

# A line with only a comment after the = sets nothing.
case_env_file_value_that_is_only_a_comment_is_empty() {
  listed_demo; linear_answers "$ONE_TEAM"
  printf '%s\n' 'LINEAR_API_KEY= # none yet' > "$(env_file)"
  out=$("$E" task ls demo 2>&1) && fail "exited zero with no key"
  case $out in *"no Linear key is saved"*) ;; *) fail "did not say no key is saved: $out" ;; esac
}

# An env file ocnus cannot read stops it, in a sentence. Going on without
# the file would lose its settings, and linear key would write it anew with
# only the key in it.
case_env_file_that_cannot_be_read_says_so() {
  saved_key; chmod 000 "$(env_file)"
  # As root the file can still be read, so there is nothing to test.
  if [ -r "$(env_file)" ]; then chmod 600 "$(env_file)"; return; fi
  out=$("$E" help 2>&1) && fail "exited zero with an env file it cannot read"
  chmod 600 "$(env_file)"
  case $out in *"cannot read $(env_file)"*) ;; *) fail "did not say it cannot read the file: $out" ;; esac
  case $out in *"line "[0-9]*) fail "gave bash's own message: $out" ;; esac
}

# With no key saved, each command that asks Linear says how to save one, and
# asks Linear nothing, though Linear has an answer ready for linear read and
# linear place. Those two, linear edit and task ls --json exit non-zero with
# nothing on stdout and why on stderr, never printing a key: a program
# reading --json gets JSON or nothing, the skills fall back to the Linear
# tools on those words, and the opened agent shows them in the list's place,
# so that a slice never looks like a card with no parent.
case_commands_without_a_key_say_how_to_save_one() {
  local cmd
  listed_demo; rm "$(env_file)"
  for cmd in 'task ls' 'task ls --json' 'linear new' 'linear read' 'linear place' 'linear edit'; do
    case $cmd in
      'linear read') fresh_answers "$(read_answer)" ;;
      'linear place') fresh_answers "$(place_answer)" ;;
      *) fresh_answers ;;
    esac
    case $cmd in
      'task ls') "$E" task ls demo </dev/null ;;
      'task ls --json') "$E" task ls demo --json </dev/null ;;
      'linear new') printf '%s\n' "$NEW_BODY" | "$E" linear new demo "$NEW_TITLE" ;;
      'linear edit') printf '%s\n' "$EDIT_BODY" | "$E" linear edit ABC-122 --title "$EDIT_NEW_TITLE" ;;
      *) "$E" linear "${cmd#linear }" ABC-122 --json </dev/null ;;
    esac >"$TMP/out" 2>"$TMP/err" && fail "$cmd exited zero with no key saved"
    case $cmd in
      'task ls' | 'linear new')
        case $(cat "$TMP/out" "$TMP/err") in
          *"ocnus linear key"*) ;;
          *) fail "$cmd did not say how to save a key: $(cat "$TMP/out" "$TMP/err")" ;;
        esac ;;
      *)
        [ -z "$(cat "$TMP/out")" ] || fail "$cmd printed on stdout: $(cat "$TMP/out")"
        case $(cat "$TMP/err") in
          *"no Linear key is saved"*"ocnus linear key"*) ;;
          *) fail "$cmd did not say how to save a key: $(cat "$TMP/err")" ;;
        esac
        case $(cat "$TMP/err") in *"$KEY"*) fail "$cmd printed the key: $(cat "$TMP/err")" ;; esac ;;
    esac
    [ "$(curl_count)" = 0 ] || fail "$cmd asked Linear with no key: $(curl_calls)"
  done
}

# --- status and the key -----------------------------------------------------

# A machine with everything linked and herdr-core running, so that only the
# key can make status exit non-zero, and a stand-in for curl, so that a case
# that saves a key never reaches the real Linear.
status_machine() {
  stub_core
  "$E" install >/dev/null || fail "install exited non-zero"
  stub_linear
}

# status's line about the key: the one after its "Linear key:" heading.
key_line() { printf '%s\n' "$1" | sed -n '/^Linear key: /{n;p;}'; }

case_status_notes_when_no_key_is_saved() {
  status_machine
  out=$("$E" status 2>&1) || fail "status exited non-zero with no key saved: $out"
  case $(key_line "$out") in
    '  note       no Linear key is saved'*) ;;
    *) fail "did not note that no key is saved: $out" ;;
  esac
  for want in 'task ls' 'the Cards panel' 'task start' 'ocnus linear key'; do
    case $(key_line "$out") in *"$want"*) ;; *) fail "the note does not name $want: $(key_line "$out")" ;; esac
  done
  case $out in *"Linear key: $(env_file)"*) ;; *) fail "did not say where the key is saved: $out" ;; esac
  case $out in *"Everything is in order."*) ;; *) fail "did not say everything is in order: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear with no key: $(curl_calls)"
}

# Linear's answer to a key it does not know, with the key echoed in its
# message, at HTTP 400.
REJECTED_WITH_KEY="{\"errors\":[{\"message\":\"Authentication failed for $KEY\",\"extensions\":{\"type\":\"authentication error\",\"userError\":true}}]}"

# A 401, and Linear's own word for a key it does not know.
case_status_says_a_rejected_key_is_a_problem() {
  status_machine; saved_key
  linear_answers "$REJECTED"; linear_status 401
  out=$("$E" status 2>&1) && fail "status exited zero for a 401: $out"
  case $(key_line "$out") in
    '  problem    Linear rejected the key. Make a new one in '*', then save it with: ocnus linear key') ;;
    *) fail "did not list the rejected key as a problem: $out" ;;
  esac
  case $out in *"$KEY"*) fail "printed the key: $out" ;; esac
  case $out in *"Everything is in order."*) fail "said everything is in order: $out" ;; esac
  rm -f "$TMP/linear/status"
  linear_answers "$REJECTED_WITH_KEY"; linear_status 400
  out=$("$E" status 2>&1) && fail "status exited zero for Linear's authentication error: $out"
  case $(key_line "$out") in
    '  problem    Linear rejected the key.'*'ocnus linear key') ;;
    *) fail "did not list the rejected key as a problem: $out" ;;
  esac
  case $out in *"$KEY"*) fail "printed the key Linear's error held: $out" ;; esac
  case $(curl_calls) in *"$KEY"*) fail "passed the key to curl as an argument: $(curl_calls)" ;; esac
}

case_status_says_a_key_that_is_not_a_key_is_a_problem() {
  status_machine
  out=$(LINEAR_API_KEY='two words' "$E" status 2>&1) && fail "status exited zero for a key that is not one: $out"
  case $(key_line "$out") in
    '  problem    LINEAR_API_KEY does not hold a Linear API key.'*'ocnus linear key') ;;
    *) fail "did not list the key as a problem: $out" ;;
  esac
  case $out in *"Linear key: LINEAR_API_KEY, exported in your environment"*) ;; *) fail "did not say the key is exported: $out" ;; esac
  case $out in *'two words'*) fail "printed the key: $out" ;; esac
  [ "$(curl_count)" = 0 ] || fail "asked Linear about something that is not a key: $(curl_calls)"
}

case_status_says_the_key_works() {
  status_machine; saved_key
  linear_answers "$VIEWER"
  out=$("$E" status 2>&1) || fail "status exited non-zero for a key that works: $out"
  [ "$(key_line "$out")" = '  works      the key of Ada Lovelace' ] || fail "did not say the key works: $out"
  case $out in *"Everything is in order."*) ;; *) fail "did not say everything is in order: $out" ;; esac
  case $out in *"$KEY"*) fail "printed the key: $out" ;; esac
  [ "$(key_given_to_curl)" = "$KEY" ] || fail "curl was not given the key on stdin: $(cat "$TMP/curl-stdin.log" 2>&1)"
  case $(curl_calls) in *viewer*) ;; *) fail "did not ask Linear whose the key is: $(curl_calls)" ;; esac
}

# A key exported in the shell wins over the file, so it is the one checked.
case_status_checks_the_exported_key_over_the_env_file() {
  status_machine; saved_key lin_api_FromTheFile
  linear_answers "$VIEWER"
  out=$(LINEAR_API_KEY=$KEY "$E" status 2>&1) || fail "status exited non-zero: $out"
  [ "$(key_given_to_curl)" = "$KEY" ] || fail "curl was given another key: $(key_given_to_curl)"
  case $out in *"Linear key: LINEAR_API_KEY, exported in your environment"*) ;; *) fail "did not say the key is exported: $out" ;; esac
  case $out in *"$KEY"* | *lin_api_FromTheFile*) fail "printed a key: $out" ;; esac
}

# A name is anyone's text: an escape sequence in it must not reach the
# terminal, nor a newline forge a line.
case_status_shows_the_owners_name_as_plain_text() {
  status_machine; saved_key
  linear_answers '{"data":{"viewer":{"id":"u-1","name":"Ada \u001b[31mLovelace\u0007\n  problem    forged"}}}'
  out=$("$E" status 2>&1) || fail "status exited non-zero: $out"
  [ "$(key_line "$out")" = '  works      the key of Ada  [31mLovelace    problem    forged' ] ||
    fail "the name was not made plain: $(key_line "$out" | od -c | head -n 10)"
  case $out in *$'\e'* | *$'\a'*) fail "printed a control character: $(printf '%s' "$out" | od -c | head -n 20)" ;; esac
}

# None of these says anything of the key, so none calls it bad or counts
# against status. $1 is what the note has to say the key was not checked for.
status_key_not_checked() {
  out=$("$E" status 2>&1) || fail "status exited non-zero when the key could not be checked ($1): $out"
  case $(key_line "$out") in
    "  note       the key was not checked: "*"$1"*) ;;
    *) fail "did not note that the key was not checked ($1): $out" ;;
  esac
  case $out in *rejected* | *"new one"*) fail "blamed the key ($1): $out" ;; esac
  case $out in *"$KEY"*) fail "printed the key ($1): $out" ;; esac
  case $out in *"Everything is in order."*) ;; *) fail "did not say everything is in order ($1): $out" ;; esac
}

case_status_notes_when_the_key_cannot_be_checked() {
  status_machine; saved_key
  # Linear out of reach.
  echo 6 > "$TMP/linear/exit"
  status_key_not_checked 'could not reach Linear (curl: (6) Could not resolve host: api.linear.app)'
  rm "$TMP/linear/exit"
  # A proxy's page in Linear's place.
  linear_answers '<html><body>502 Bad Gateway</body></html>'; linear_status 502
  status_key_not_checked 'something between this machine and Linear answered for it, with HTTP status 502'
  rm "$TMP/linear/status"
  # An answer that names nobody did not come from Linear.
  linear_answers '{"data":{"viewer":null}}'
  status_key_not_checked "Linear's answer did not say whose key it is"
  # No jq. Only the key needs it once the settings file is gone.
  rm "$HOME/.config/ocnus/settings.json"
  hide_cmd jq
  status_key_not_checked 'jq is not installed'
  # No curl.
  hide_cmd curl
  status_key_not_checked 'curl is not installed'
}

# --- whether the key can change cards ---------------------------------------
#
# Linear says nothing of what a key may do, so status and linear key ask it
# to change a card that cannot exist. A key without Write permission is
# refused, and one with it is told there is no such card.

# status's second line about the key, under the one key_line gives, or the
# line after them when there is none.
write_line() { printf '%s\n' "$1" | sed -n '/^Linear key: /{n;n;p;}'; }

# Linear's error that is neither a refusal, a card it does not have, nor its
# rate limit, which holds ocnus back (test/linear-limit.sh), with the key
# echoed in its message.
ODD_ERROR_WITH_KEY="{\"errors\":[{\"message\":\"Internal error for $KEY\",\"extensions\":{\"type\":\"internal error\",\"code\":\"INTERNAL_SERVER_ERROR\"}}]}"

# At 400 and at 403 alike: a 403 is Linear's own refusal here, not a
# rejected key, since the key has just said whose it is.
case_status_says_a_key_that_cannot_write_is_a_problem() {
  status_machine; saved_key
  for status in 400 403; do
    fresh_answers "$VIEWER" "$NO_WRITE"; linear_status_at 2 "$status"
    out=$("$E" status 2>&1) && fail "status exited zero for a key that cannot write ($status): $out"
    [ "$(key_line "$out")" = '  works      the key of Ada Lovelace' ] || fail "did not say the key works ($status): $out"
    case $(write_line "$out") in
      '  problem    The key can read cards but not change them'*'Write permission'*', then save it with: ocnus linear key') ;;
      *) fail "did not list a key that cannot write as a problem ($status): $out" ;;
    esac
    case $out in *rejected*) fail "said Linear rejected the key ($status): $out" ;; esac
    case $out in *"Everything is in order."*) fail "said everything is in order ($status): $out" ;; esac
    case $out in *"$KEY"*) fail "printed the key ($status): $out" ;; esac
  done
}

case_status_says_the_key_can_write() {
  status_machine; saved_key
  for status in 200 400; do
    fresh_answers "$VIEWER" "$NO_SUCH_CARD"; linear_status_at 2 "$status"
    out=$("$E" status 2>&1) || fail "status exited non-zero for a key that can write ($status): $out"
    [ "$(key_line "$out")" = '  works      the key of Ada Lovelace' ] || fail "did not say the key works ($status): $out"
    [ "$(write_line "$out")" = '  writes     the key can change cards' ] ||
      fail "did not say the key can change cards ($status): $out"
    case $out in *"Everything is in order."*) ;; *) fail "did not say everything is in order ($status): $out" ;; esac
    case $out in *"$KEY"*) fail "printed the key ($status): $out" ;; esac
  done
}

# What status asks Linear to change, the Nth call's query and variables, as
# one line of JSON.
sent_change() { sent_body "$1" | jq -c '{query, variables}' 2>/dev/null; }

# What a run of status asked Linear: two calls in all, the question of whose
# the key is and then the one change, of the nil UUID with nothing in it. $1
# says which key the run had.
status_asked_only_the_change() {
  local want='{"query":"mutation { issueUpdate(id: \"00000000-0000-0000-0000-000000000000\", input: {}) { success } }","variables":{}}'
  [ "$(curl_count)" = 2 ] || fail "asked Linear $(curl_count) times, not twice ($1): $(curl_calls)"
  case $(sent_body 1) in *mutation*) fail "the first call was a change ($1): $(sent_body 1)" ;; esac
  [ "$(sent_change 2)" = "$want" ] || fail "asked for the change ($1): $(sent_change 2)"
}

# Whatever the key may do, status asks one change, of the nil UUID with
# nothing in it, and no other.
case_status_asks_to_change_only_a_card_that_cannot_exist() {
  status_machine; saved_key
  fresh_answers "$VIEWER" "$NO_SUCH_CARD"
  "$E" status >/dev/null 2>&1 || fail "status exited non-zero for a key that can write"
  status_asked_only_the_change 'a key that can write'
  fresh_answers "$VIEWER" "$NO_WRITE"; linear_status_at 2 400
  "$E" status >/dev/null 2>&1 && fail "status exited zero for a key that cannot write"
  status_asked_only_the_change 'a key that cannot write'
}

# None of these says anything of the key, so none calls it bad or counts
# against status. $1 is what the note has to say it was not checked for.
status_write_not_checked() {
  out=$("$E" status 2>&1) || fail "status exited non-zero when it could not tell ($1): $out"
  [ "$(key_line "$out")" = '  works      the key of Ada Lovelace' ] || fail "did not say the key works ($1): $out"
  case $(write_line "$out") in
    "  note       whether the key can change cards was not checked: "*"$1"*) ;;
    *) fail "did not note that it was not checked ($1): $out" ;;
  esac
  case $out in *problem* | *"not change them"*) fail "blamed the key ($1): $out" ;; esac
  case $out in *"$KEY"*) fail "printed the key ($1): $out" ;; esac
  case $out in *"Everything is in order."*) ;; *) fail "did not say everything is in order ($1): $out" ;; esac
}

case_status_notes_when_it_cannot_tell_whether_the_key_can_write() {
  status_machine; saved_key
  # Linear out of reach once it has said whose the key is.
  fresh_answers "$VIEWER"; linear_gone_from 2
  status_write_not_checked 'could not reach Linear (curl: (6) Could not resolve host: api.linear.app)'
  rm "$TMP/linear/exit-from"
  # A proxy's page in Linear's place.
  fresh_answers "$VIEWER" '<html><body>502 Bad Gateway</body></html>'; linear_status_at 2 502
  status_write_not_checked 'something between this machine and Linear answered for it, with HTTP status 502'
  rm "$TMP/linear/2.status"
  # Linear's own error, of another kind, with the key in it.
  fresh_answers "$VIEWER" "$ODD_ERROR_WITH_KEY"
  status_write_not_checked 'Linear answered with an error: Internal error for <the key>'
  # An answer with no error in it.
  fresh_answers "$VIEWER" '{"data":{"issueUpdate":{"success":false}}}'
  status_write_not_checked "Linear's answer did not say whether the key can change cards"
}

# With no key that works there is nothing to ask about writing.
case_status_asks_nothing_about_writing_without_a_working_key() {
  status_machine
  out=$("$E" status 2>&1)
  case $(write_line "$out") in '  '*) fail "added a line under the key with no key saved: $out" ;; esac
  saved_key
  fresh_answers "$REJECTED"; linear_status_at 1 401
  out=$("$E" status 2>&1)
  case $(write_line "$out") in '  '*) fail "added a line under a rejected key: $out" ;; esac
  rm "$TMP/linear/1.status"
  fresh_answers "$VIEWER"
  out=$(LINEAR_API_KEY='two words' "$E" status 2>&1)
  case $(write_line "$out") in '  '*) fail "added a line under a key that is not one: $out" ;; esac
  echo 6 > "$TMP/linear/exit"
  out=$("$E" status 2>&1)
  case $(write_line "$out") in '  '*) fail "added a line under a key it could not check: $out" ;; esac
  rm "$TMP/linear/exit"
  [ -z "$(changes_sent)" ] || fail "asked Linear for a change: $(changes_sent)"
}

# linear key saves a key that cannot write: task ls and the Cards panel work
# with it. It says so after it has saved it.
case_linear_key_saves_a_key_that_cannot_write_and_says_so() {
  stub_linear; linear_answers "$VIEWER" "$NO_WRITE"; linear_status_at 2 400
  out=$(printf '%s\n' "$KEY" | "$E" linear key 2>&1) || fail "linear key exited non-zero: $out"
  [ "$(key_in_file)" = "$KEY" ] || fail "the env file holds: $(cat "$(env_file)" 2>&1)"
  want="Saved the Linear key of Ada Lovelace in $(env_file)"
  [ "$(printf '%s\n' "$out" | head -n 1)" = "$want" ] || fail "did not say first that it saved the key: $out"
  case $(printf '%s\n' "$out" | sed -n 2p) in
    '  note      The key can read cards but not change them'*'Write permission'*', then save it with: ocnus linear key') ;;
    *) fail "did not say the key cannot change cards: $out" ;;
  esac
  case $out in *"$KEY"*) fail "printed the key: $out" ;; esac
}

case_linear_key_says_nothing_more_for_a_key_that_can_write() {
  stub_linear; linear_answers "$VIEWER" "$NO_SUCH_CARD"
  out=$(printf '%s\n' "$KEY" | "$E" linear key 2>&1) || fail "linear key exited non-zero: $out"
  [ "$(key_in_file)" = "$KEY" ] || fail "the env file holds: $(cat "$(env_file)" 2>&1)"
  [ "$out" = "Saved the Linear key of Ada Lovelace in $(env_file)" ] || fail "said more than that it saved the key: $out"
}

case_linear_key_notes_when_it_cannot_tell_whether_the_key_can_write() {
  stub_linear; linear_answers "$VIEWER" "$ODD_ERROR_WITH_KEY"
  out=$(printf '%s\n' "$KEY" | "$E" linear key 2>&1) || fail "linear key exited non-zero: $out"
  [ "$(key_in_file)" = "$KEY" ] || fail "the env file holds: $(cat "$(env_file)" 2>&1)"
  case $(printf '%s\n' "$out" | sed -n 2p) in
    '  note      could not check whether the key can change cards: Linear answered with an error: Internal error for <the key>') ;;
    *) fail "did not note that it could not check: $out" ;;
  esac
  case $out in *"not change them"*) fail "said the key cannot change cards: $out" ;; esac
  case $out in *"$KEY"*) fail "printed the key: $out" ;; esac
}

# The same for anything there that is not a file, such as a folder: skipping
# it would hide that the settings are not where ocnus reads them.
case_env_file_that_is_not_a_file_says_so() {
  mkdir -p "$(env_file)"
  out=$("$E" help 2>&1) && fail "exited zero with a folder where the env file should be"
  case $out in *"$(env_file) is not a file"*) ;; *) fail "did not say the env file is not a file: $out" ;; esac
}
