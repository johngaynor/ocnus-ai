# The stand-in programs a case puts in its folder, such as the herdr-app,
# hc, curl and launchctl in its bin folder. Sourced by test/run.sh, as every
# file in test/helpers/ is, for every case.
#
# macOS checks each program file the first time it runs, and the program
# waits until the check is done (test/TIMES.md). A stand-in written fresh in
# each case, with the case's folder in it, is a new file in every case, so
# every case waited on the check for each of its stand-ins. stand_in has the
# run keep each stand-in once, with no case's folder in it, and gives each
# case a hard link to that one file, which macOS has checked already.

# stand_in <path>: make the program whose text is on stdin the case's <path>,
# in place of whatever is there, as `cat > <path>; chmod +x <path>` did.
#
# In a run, which names to setup the folder its programs are kept in
# (PROGRAMS), each place the text names the case's folder, $TMP, becomes
# ${STAND_IN_CASE}, which a line after the shebang sets as the program runs,
# from its own path ($0): the path up to its deepest case.XXXXXX folder, the
# folder setup made for the case (helpers/case.sh). So the program still
# works where the case moves it inside its folder, and in a case of a run
# that a case starts (test/runner.sh). The run keeps the text in PROGRAMS,
# read-only, named by its checksum, and <path> becomes a hard link to it. A
# name that is there already is used only when its text is this text, so two
# texts that share a checksum never share a file.
#
# The case's folder must not stand in single quotes in the text, where
# ${STAND_IN_CASE} would be read as it is: the case fails, saying so, and
# gets a file of its own.
#
# So a stand-in is never written over. A case that changes one for itself
# writes it again with stand_in, which links its <path> to the file of the
# new text, which no other case runs unless it writes the same text, and
# writing over it the old way fails, with Permission denied.
#
# A case with no such folder, as one run alone with run.sh --case, gets a
# file of its own, as does a program with the case's folder in it that is
# not run by sh or bash.
#
# It runs rm, ln, chmod and cksum by their paths, so that a stand-in the
# case has for one of them does not take its place.
stand_in() {
  local text=''
  IFS= read -r -d '' text || true
  stand_in_linked "$1" && return 0
  { /bin/rm -f "$1" && printf '%s' "$text" > "$1" && /bin/chmod +x "$1"; } ||
    fail "could not write the stand-in $1"
}

# The line stand_in puts after a program's shebang: it sets STAND_IN_CASE to
# the case's folder, from the program's own path, in sh and in bash.
STAND_IN_LINE='STAND_IN_CASE=$0; case $STAND_IN_CASE in /*) ;; *) STAND_IN_CASE=$PWD/$STAND_IN_CASE ;; esac; STAND_IN_CASE=${STAND_IN_CASE%"/${STAND_IN_CASE##*/case.??????/}"}'

# stand_in_linked <path>: in a run, link <path> to the run's copy of $text,
# as stand_in says. Fails, changing nothing, when it can't.
stand_in_linked() {
  local t=$text first rest r='${STAND_IN_CASE}' base name n=0 kept new
  [ -n "${PROGRAMS:-}" ] && [ -d "$PROGRAMS" ] || return 1
  case ${TMP##*/} in case.??????) ;; *) return 1 ;; esac
  case $t in
    *"'$TMP"*)
      fail "the stand-in $1 names the case's folder in single quotes, where \${STAND_IN_CASE} would not be read: quote it with double quotes"
      return 1 ;;
    *"$TMP"*)
      first=${t%%$'\n'*} rest=${t#*$'\n'}
      [ "$first" != "$t" ] || rest=''
      case $first in '#!'*sh | '#!'*sh' '*) ;; *) return 1 ;; esac
      t="$first
$STAND_IN_LINE
${rest//"$TMP"/$r}" ;;
  esac
  base=$(/usr/bin/cksum <<< "$t") || return 1
  base=$PROGRAMS/${base// /-} name=$base
  until [ -f "$name" ] && { kept=''; IFS= read -r -d '' kept < "$name"; [ "$kept" = "$t" ]; }; do
    if [ -f "$name" ]; then
      n=$((n + 1)) name=$base.$n
    else
      # Written under a name of its own, then linked to its name in one step,
      # so that a case that finds the name finds the whole text.
      new=$PROGRAMS/.new.$$.$RANDOM
      { printf '%s' "$t" > "$new" && /bin/chmod 555 "$new"; } || { /bin/rm -f "$new"; return 1; }
      /bin/ln "$new" "$name" 2>/dev/null
      /bin/rm -f "$new"
      [ -f "$name" ] || return 1
    fi
  done
  /bin/ln -f "$name" "$1"
}
