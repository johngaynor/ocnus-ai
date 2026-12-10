# The rules hook: the rules every agent `task new` and `task build` start is
# held to, whatever its step and whatever its skills say. An agent never
# merges a pull request, never turns on auto-merge, since the human merges
# each pull request, never runs a pull request's check again to get past a
# failure, which is fixed instead, nor starts a workflow or a pipeline by
# hand, never reads ocnus's env file, which holds the human's keys
# (common.sh), and never runs the whole test suite in a card's task in
# ocnus's repo unless scripts/test-areas says the change needs every area,
# since the pull request's checks run it. The skills say so too, but a rule
# that must hold every time is a hook's to hold: a PreToolUse hook on every
# tool, which Claude Code runs before each call, and whose deny stops the
# call and tells the agent the rule it broke. The hook is cli/agent-rules, which says what
# it denies, how it reads a command, and what it cannot see: a query or field
# read from a file or a here-document, gh's, glab's and git's aliases, push
# options git takes from its config, a client other than gh, glab and git,
# a read that does not name the file, an edit, an empty commit or a
# reopening that runs a check again, and a whole-suite run started some
# other way than npm test, test/run.sh or just test.
#
# It is given with --settings= by profile_args (task.sh), beside the
# permission hook (asks.sh) and, while recording is on, the hooks that mark
# the agent's time (host.sh), so it binds the whole session, and no other.
# A hook in a skill's frontmatter would not do: a skill's hooks stay on for
# the rest of the session once it has loaded, so they would bind the steps
# after it too, and they would be off before its skill had loaded.
#
# The hook is a perl script, as cli/host-mark is, since it runs before each
# tool call: perl with JSON::PP starts in about 10 ms, where cli/ocnus takes
# about 110. An agent on a machine without them starts without the hook.

# The settings, as one line of JSON for claude's --settings=, that give an
# agent the rules hook: cli/agent-rules, told where ocnus's env file is, each
# path quoted for the shell that runs it. It is put together without jq, as
# ask_hooks is. It fails when perl, or perl's JSON::PP, is not there.
rule_hooks() {
  local cmd
  perl -MJSON::PP -e 1 >/dev/null 2>&1 || return 1
  cmd="$(sh_quote "$REPO/cli/agent-rules") $(sh_quote "$ENV_FILE")"
  printf '{"hooks":{"PreToolUse":[{"matcher":"*","hooks":[{"type":"command","command":"%s"}]}]}}' \
    "$(json_str "$cmd")"
}
