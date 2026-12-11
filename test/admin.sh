# Tests for what is the Admin chats' alone: `ocnus admin`, which keeps a
# space's Admin chats with the code that keeps its Brainstorm and
# Orchestrate chats (cli/lib/brainstorm.sh), each of the third kind: what
# its prompts say, prompts/admin.md and, for the Dashboard's own Admin
# chats, prompts/admin-dashboard.md. Their name, labels, record, restart,
# close, and the prompt and flags their claude starts with, every tool and
# no permission prompts, are checked beside the Orchestrate chats', in
# test/orchestrate.sh, whose cases loop over both kinds, and the flags of
# every kind in test/brainstorm.sh, which also has what the brainstorm mod
# draws of every kind. No case here starts a chat. Sourced by test/run.sh.

# --- what the chat is told --------------------------------------------------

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
