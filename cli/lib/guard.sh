# The guard on a worktree's copy of ocnus. Sourced by cli/ocnus.

# A copy of ocnus in a linked git worktree is a change being built, not
# the copy this machine runs. Run without being asked to act on the real
# machine, it runs only the commands that read, and stops before any other
# does anything: a slip must not open a real tab, make a real task, change a
# card in Linear, or change the human's spaces, hand-offs, links or skills.
# OCNUS_LIVE=1, set for the run, lets it act on the machine for real. The
# file cannot set it (see load_env in cli/ocnus), so it is never left on
# for every run. The main checkout and an npm install are never guarded.

# 1 while this run is a worktree's copy that was not asked to act on the real
# machine. guard_worktree sets it; `store` in handoff.sh then opens the
# hand-off store read-only, so that a read cannot change it either.
GUARDED=0

# Whether this copy is in a linked git worktree. Its .git is then a file whose
# gitdir: line names a folder in the worktrees/ folder of the repo it was made
# from. The main checkout has a .git folder, an npm install has no .git, and
# a submodule's .git file points into modules/. The shell reads the file, so
# no git is needed. Only where this script is counts, never the folder it is
# run from, so plain `ocnus` run inside a worktree is not guarded.
is_worktree_copy() {
  local line='' re='^gitdir:[[:space:]]*(.*/)?worktrees/[^/]+/?$'
  [ -f "$REPO/.git" ] || return 1
  { IFS= read -r line || [ -n "$line" ]; } < "$REPO/.git" 2>/dev/null || return 1
  line=${line%$'\r'}
  [[ $line =~ $re ]]
}

# Whether a command line only reads. The list names what may run, not what
# may not, so a command added later is refused until it is added here. A
# command is added only when every form of it allowed here leaves the
# machine as it was, the hand-off store included, but for the lines the
# request log gains for the requests it sends Linear, which spend the saved
# key's requests whichever copy sends them (linear-usage.sh). CLAUDE.md's
# Working in a worktree lists these reads, and a case in test/guard.sh
# checks that the two match.
is_read() {
  local word card=0 json=0
  case ${1:-help} in
    help | -h | --help | status) return 0 ;;
    space)
      case ${2:-} in
        ls | list) return 0 ;;
        # With keys after the name it writes the space's teams.
        team) [ "$#" -le 3 ] ;;
        # The name alone, or with --json: on and off write its automerge
        # file, and off and on its retry file.
        automerge | retry)
          [ -n "${3:-}" ] && [ "${3#-}" = "$3" ] || return 1
          case $# in
            3) return 0 ;;
            4) [ "$4" = --json ] ;;
            *) return 1 ;;
          esac
          ;;
        *) return 1 ;;
      esac
      ;;
    profile)
      case ${2:-} in
        ls | list) return 0 ;;
        *) return 1 ;;
      esac
      ;;
    linear)
      case ${2:-} in
        archive | usage)
          case $# in
            2) return 0 ;;
            3) [ "$3" = --json ] ;;
            *) return 1 ;;
          esac
          ;;
        # With the team alone after it: anything more, or no team, is refused.
        moves) [ "$#" -eq 3 ] ;;
        # With a space, or --all, and at least one word: it only reads,
        # whatever the words.
        search) [ "$#" -ge 4 ] ;;
        *) return 1 ;;
      esac
      ;;
    # check, view, checks and diff only read, from the code host and from
    # here: open and close change a pull request.
    pr)
      case ${2:-} in
        check | view | checks | diff) return 0 ;;
        *) return 1 ;;
      esac
      ;;
    # fast with a card after it puts the card on the fast track or takes it
    # off, which changes the settings file.
    tests)
      case $# in
        1) return 0 ;;
        2) [ "$2" = --json ] || [ "$2" = ls ] || [ "$2" = fast ] ;;
        3) { [ "$2" = ls ] || [ "$2" = fast ]; } && [ "$3" = --json ] ;;
        *) return 1 ;;
      esac
      ;;
    approval | billing | chain | channel | forge | stack | usage)
      case $# in
        1) return 0 ;;
        2) [ "$2" = --json ] ;;
        *) return 1 ;;
      esac
      ;;
    task)
      case ${2:-} in
        ls | list | log | report | digest | findings | flags | asks | events | stack) return 0 ;;
        # handover with --check after its space and card, alone or with
        # --json, only says whether the card can go, and after its space
        # alone, or --all, whether each card can: without it, it hands the
        # card over.
        handover)
          case ${3:-} in '') return 1 ;; --all) ;; -*) return 1 ;; esac
          if [ "${4:-}" = --check ]; then
            case $# in
              4) return 0 ;;
              5) [ "$5" = --json ] ;;
              *) return 1 ;;
            esac
          else
            [ "$3" != --all ] || return 1
            case ${4:-} in '' | -*) return 1 ;; esac
            case $# in
              5) [ "$5" = --check ] ;;
              6) [ "$5" = --check ] && [ "$6" = --json ] ;;
              *) return 1 ;;
            esac
          fi
          ;;
        # A space and a card, alone or with --json: --end ends a process.
        # screen takes nothing else.
        screen | shells)
          [ -n "${3:-}" ] && [ -n "${4:-}" ] && [ "${3#-}" = "$3" ] && [ "${4#-}" = "$4" ] || return 1
          case $# in
            4) return 0 ;;
            5) [ "$5" = --json ] ;;
            *) return 1 ;;
          esac
          ;;
        *) return 1 ;;
      esac
      ;;
    # status, alone or with --json, says whether the page is serving: plain
    # web and start serve it, and stop ends it.
    web)
      [ "${2:-}" = status ] || return 1
      case $# in
        2) return 0 ;;
        3) [ "$3" = --json ] ;;
        *) return 1 ;;
      esac
      ;;
    host)
      case ${2:-} in
        '') [ "$#" -le 1 ] ;;
        --json) [ "$#" -eq 2 ] ;;
        report)
          [ "$#" -gt 3 ] || return 0
          [ "$#" -eq 6 ] || return 1
          for word in "${@:3}"; do
            case $word in --card) card=1 ;; --json) json=1 ;; esac
          done
          [ "$card$json" = 11 ]
          ;;
        *) return 1 ;;
      esac
      ;;
    *) return 1 ;;
  esac
}

# A command line as a shell would read it back, each word quoted only when it
# needs to be.
shell_words() {
  local w out=''
  for w in "$@"; do
    case $w in
      '' | *[!A-Za-z0-9_./:=@%+,-]*) w=$(sh_quote "$w") ;;
    esac
    out="$out${out:+ }$w"
  done
  printf '%s' "$out"
}

# Stop a worktree's copy before a command that would change the machine, and
# say which copy to run instead. Run before the command is dispatched.
guard_worktree() {
  is_worktree_copy || return 0
  [ "${OCNUS_LIVE:-}" != 1 ] || return 0
  GUARDED=1
  ! is_read "$@" || return 0
  die "this is the copy of ocnus in the worktree $REPO. It runs only the commands that read, which CLAUDE.md's Working in a worktree lists, so \`$(shell_words "$@")\` was not run: it could change this machine's Herdr, spaces and tasks, hand-offs, host readings, Linear key or cards, or Claude Code's skills, agents and trust file.
  - For the card's own steps, such as recording a hand-off, run plain \`ocnus\`: the copy this machine runs, not this one.
  - To try a command that changes the machine, write a test case for it, in test/.
  - To run it on this machine for real, only when that is wanted:
      OCNUS_LIVE=1 $(shell_words "$REPO/cli/ocnus" "$@")"
}
