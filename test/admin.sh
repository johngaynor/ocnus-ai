# Tests for what is the Admin chats' alone: `ocnus admin`, which keeps a
# space's Admin chats with the code that keeps its Brainstorm and
# Orchestrate chats (cli/lib/brainstorm.sh), each of the third kind: what
# its claude is started with, every tool and no permission prompts, and
# what it is told (prompts/admin.md), and with --dashboard the Dashboard's
# own Admin chats, told prompts/admin-dashboard.md. Their name, labels,
# record, restart and close are checked beside the Orchestrate chats', in
# test/orchestrate.sh, which loops over both kinds, and what the brainstorm
# mod draws of every kind is in test/brainstorm.sh. chat_core stands in for
# hc, and no case starts a real claude. Sourced by test/run.sh.

. "${BASH_SOURCE[0]%/*}/shared/chats.sh"

# --- what the chat is told --------------------------------------------------

# claude is told prompts/admin.md, with the space's name, its repos and its
# teams filled in, may work in each repo that is on this machine, and runs
# on the account billing names, as an Orchestrate chat does. Unlike the other
# kinds, it is denied no tool, and starts with
# --permission-mode=bypassPermissions, so that no permission prompt shows.
# The Dashboard's Admin chat is told prompts/admin-dashboard.md, with every
# space filled in, and may work in every space's repos, each once.
case_admin_tells_the_chat_its_space() {
  chat_demo
  SHELL=/bin/zsh "$E" admin demo --json >/dev/null 2>"$TMP/err" || fail "admin exited non-zero: $(cat "$TMP/err")"
  local prompt want set
  set="--settings={\"statusLine\":{\"type\":\"command\",\"command\":\"$(CHAT_LINE | sed 's/"/\\"/g')\"}}"
  prompt=$(chat_prompt)
  [ -n "$prompt" ] || { fail "claude was given no --append-system-prompt=: $(hc_run_argv)"; return; }
  for want in "Admin chat of the ocnus space \`demo\`" "- api: $HOME/Dev/api" "- gone: $HOME/Dev/gone (not on this machine)" \
      "The space's Linear teams: ABC."; do
    case $prompt in *"$want"*) ;; *) fail "the prompt does not have '$want': $prompt" ;; esac
  done
  case $prompt in *'{space}'* | *'{repos}'* | *'{teams}'*) fail "the prompt has a mark not filled in: $prompt" ;; esac
  want=$(jq -cn --arg prompt "--append-system-prompt=$prompt" --arg api "--add-dir=$HOME/Dev/api" \
    --arg web "--add-dir=$HOME/Dev/web" --arg set "$set" '
    ["/bin/zsh", "-lic", "exec \"$@\"", "/bin/zsh", "env", "-u", "ANTHROPIC_API_KEY", "-u", "ANTHROPIC_AUTH_TOKEN",
     "-u", "CLAUDE_CODE_AGENT", "-u", "OCNUS_CARD", "-u", "OCNUS_SPACE", "claude", $prompt, $api, $web,
     "--permission-mode=bypassPermissions", $set]')
  [ "$(hc_run_argv)" = "$want" ] || fail "the Admin chat's command is not as wanted: $(hc_run_argv)"
  # The Dashboard's: every space, and every space's repos.
  mkdir -p "$HOME/Dev/ops/.git"
  space_made other "$HOME/Dev/ops" "$HOME/Dev/api"
  space_team_made other OPS
  rm -f "$TMP/hc-run.json"
  SHELL=/bin/zsh "$E" admin --dashboard --json >/dev/null 2>"$TMP/err" || fail "admin --dashboard exited non-zero: $(cat "$TMP/err")"
  prompt=$(chat_prompt)
  [ -n "$prompt" ] || { fail "the Dashboard's claude was given no --append-system-prompt=: $(hc_run_argv)"; return; }
  for want in "You are the Dashboard's Admin chat" "The space \`demo\`." "The space \`other\`." "- ops: $HOME/Dev/ops" \
      'Its Linear teams: OPS.'; do
    case $prompt in *"$want"*) ;; *) fail "the Dashboard's prompt does not have '$want': $prompt" ;; esac
  done
  case $prompt in *'{spaces}'* | *'{space}'* | *'{repos}'* | *'{teams}'*) fail "the Dashboard's prompt has a mark not filled in: $prompt" ;; esac
  [ "$(run_opt --cwd)" = "$HOME/.config/ocnus/dashboard" ] || fail "the chat is not in the Dashboard's folder: $(hc_run_opts)"
  want=$(jq -cn --arg prompt "--append-system-prompt=$prompt" --arg api "--add-dir=$HOME/Dev/api" \
    --arg web "--add-dir=$HOME/Dev/web" --arg ops "--add-dir=$HOME/Dev/ops" --arg set "$set" '
    ["/bin/zsh", "-lic", "exec \"$@\"", "/bin/zsh", "env", "-u", "ANTHROPIC_API_KEY", "-u", "ANTHROPIC_AUTH_TOKEN",
     "-u", "CLAUDE_CODE_AGENT", "-u", "OCNUS_CARD", "-u", "OCNUS_SPACE", "claude", $prompt, $api, $web, $ops,
     "--permission-mode=bypassPermissions", $set]')
  [ "$(hc_run_argv)" = "$want" ] || fail "the Dashboard's Admin chat's command is not as wanted: $(hc_run_argv)"
}

# Each Admin prompt, a space's and the Dashboard's, says what the chat is:
# the Admin chat, with every tool and no permission prompts, which may edit
# files, commit, push a branch, open a pull request and run any command, the
# `ocnus task` session commands too. It asks the human first before each of
# the five things that can't be undone: a merge, `ocnus task close --task`,
# deleting files, a push to a default branch and a force-push, every time,
# in a message of its own, naming what it would do, and only a yes to that
# question runs it. It says the repos are the copies every task's worktree
# is made from, so a change left on a default branch reaches the next
# task's worktree. It is not a card's agent, and it points to `ocnus help`
# for the card and session commands.
case_admin_prompt_says_what_the_chat_is() {
  local prompt f text want
  for prompt in admin admin-dashboard; do
    f=$ROOT/prompts/$prompt.md
    [ -f "$f" ] || { fail "there is no prompts/$prompt.md"; continue; }
    text=$(tr '\n' ' ' < "$f")
    for want in 'You have every tool, and no permission prompt shows' 'edit files' 'commit in ' \
        'make and push a branch' 'open a pull request' 'run any command' \
        'the `ocnus task` commands that manage a card'"'"'s session included' \
        'you ask the human first before each of them' 'merging a pull request' '`ocnus task answer` and `merge`' \
        "throwing a card's task away with \`ocnus task close --task\`" 'deleting files or folders' \
        "pushing to a repo's default branch" 'force-pushing' \
        'Ask in this chat every time, even when the human has just told you to, in a message of its own that asks nothing else' \
        'name what you would do' 'Only a yes to that question runs it.' 'When they say anything else, do nothing of it.' \
        'A yes to another question, or to a message with other offers, is not a yes to it.' \
        "repos are the copies every task's worktree is made from, so a change you leave on a repo's default branch reaches the next task's worktree" \
        "You are not a card's agent" 'you record no hand-off with `ocnus task handoff`' 'you run no `sdlc-` skill' \
        'run `ocnus help`'; do
      case $text in *"$want"*) ;; *) fail "prompts/$prompt.md does not say '$want'" ;; esac
    done
  done
  text=$(tr '\n' ' ' < "$ROOT/prompts/admin.md")
  for want in 'Admin chat of the ocnus space `{space}`' '{repos}' "The space's Linear teams: {teams}"; do
    case $text in *"$want"*) ;; *) fail "prompts/admin.md does not say '$want'" ;; esac
  done
  text=$(tr '\n' ' ' < "$ROOT/prompts/admin-dashboard.md")
  for want in "You are the Dashboard's Admin chat" "You are no one space's chat" '{spaces}' "commit in every space's repos"; do
    case $text in *"$want"*) ;; *) fail "prompts/admin-dashboard.md does not say '$want'" ;; esac
  done
  case $text in *'{space}'* | *'{repos}'* | *'{teams}'*) fail "prompts/admin-dashboard.md has a mark of a space's prompt" ;; esac
}
