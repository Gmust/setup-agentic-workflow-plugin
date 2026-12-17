#!/bin/sh
# task-loop commit guard: a PreToolUse hook (matcher "Bash|PowerShell").
#
# Blocks git/gh shell commands that commit, publish, switch branches, or throw
# away work, and every gh api call, so nothing reaches history or GitHub
# without the user's explicit yes.
# It only sees Bash/PowerShell commands: MCP tool calls (Jira, GitHub
# connectors) are not covered and rely on the skill's instructions.
#
#   guard-git.sh           enforce only while .task-loop/lock exists in the repo
#                          of $CLAUDE_PROJECT_DIR or of the hook input's cwd;
#                          always enforce when the hook fires inside a
#                          task-loop-reviewer subagent (agent_type in the input)
#   guard-git.sh --always  always enforce (the reviewer agent's own hook)
#
# The plugin registers it once in hooks/hooks.json without an argument: plugin
# agents can't carry hooks, so the reviewer is recognised by its agent_type
# ("task-loop:task-loop-reviewer"). The standalone install registers it from
# the skill's and the agent's frontmatter.
#
# Exit 2 blocks the tool call; stderr is shown to Claude. Exit 0 allows it.
# Plain POSIX sh + grep + sed: runs under sh on macOS/Linux and Git Bash on
# Windows. This file must keep LF line endings (see .gitattributes); with CRLF
# the shell fails with exit 2, which would block every command.
# It is a safety net against accidents, not a sandbox.

mode=${1:-}
input=$(cat)
# One line; JSON strings hold no raw newlines, so this only joins pretty-printing.
flat=$(printf '%s' "$input" | tr '\r\n' '  ')

# Value of a top-level-looking JSON string field ("command", "cwd"), still escaped.
json_field() {
  printf '%s' "$flat" | sed -nE "s/.*\"$1\"[[:space:]]*:[[:space:]]*\"(([^\"\\\\]|\\\\.)*)\".*/\\1/p"
}

if [ "$mode" != "--always" ]; then
  if json_field agent_type | grep -Eq '(^|:)task-loop-reviewer$'; then mode=--always; fi
fi

if [ "$mode" != "--always" ]; then
  cwd=$(json_field cwd | sed 's/\\\\/\\/g')
  locked=""
  for d in "${CLAUDE_PROJECT_DIR:-.}" "$cwd"; do
    [ -n "$d" ] || continue
    top=$(git -C "$d" rev-parse --show-toplevel 2>/dev/null) || continue
    if [ -f "$top/.task-loop/lock" ]; then locked=1; break; fi
  done
  [ -n "$locked" ] || exit 0
fi

# Only tool_input.command (so the description can't trigger a block), with JSON
# escapes decoded: \\ kept as one backslash; line continuations joined with a
# space (bash backslash-newline, PowerShell backtick-newline, either with CRLF);
# other \n and \r become "; " (a command separator, so the next line's git/gh is
# seen); \t a space; \" a quote.
cmd=$(json_field command)
[ -n "$cmd" ] || cmd=$flat
sep=$(printf '\001')
cmd=$(printf '%s' "$cmd" | sed -e "s/\\\\\\\\/$sep/g" -e "s/$sep\\\\r\\\\n/ /g" -e "s/$sep\\\\n/ /g" -e 's/`\\r\\n/ /g' -e 's/`\\n/ /g' -e 's/\\[nr]/; /g' -e 's/\\t/ /g' -e 's/\\"/"/g' -e "s/$sep/\\\\/g")

start='(^|[^[:alnum:]_.-])'
end='([^[:alnum:]_-]|$)'
# git [global options] <subcommand>; option values may be quoted
arg="(\"[^\"]*\"|'[^']*'|[^[:space:]]+)"
git_opts="([[:space:]]+(-C|-c)[[:space:]]+${arg}|[[:space:]]+-[pP]|[[:space:]]+(--git-dir|--work-tree|--namespace|--config-env|--exec-path)[[:space:]]+${arg}|[[:space:]]+--[a-z-]+(=${arg})?)*"
git_cmds='(commit|push|pull|merge|rebase|reset|checkout|switch|restore|clean|cherry-pick|revert|am|branch[[:space:]]+(-[a-zA-Z]*[dDmMfF][a-zA-Z]*|--(delete|move|force)))'
git_re="${start}git${git_opts}[[:space:]]+${git_cmds}${end}"
# git stash is an allowlist: drop the read-only forms, then any stash left is blocked.
no_ro_stash=$(printf '%s' "$cmd" | sed -E "s/git${git_opts}[[:space:]]+stash[[:space:]]+(create|list|show)${end}/ ; /g")
stash_re="${start}git${git_opts}[[:space:]]+stash${end}"

gh_verbs='(pr[[:space:]]+(merge|close|reopen|review|comment|edit|create|ready|checkout|update-branch|lock|unlock|revert)|issue[[:space:]]+(close|reopen|comment|edit|create|delete|transfer|develop|pin|unpin|lock|unlock)|release[[:space:]]+(create|edit|delete|upload)|repo[[:space:]]+(create|delete|edit|sync|fork|rename|archive|unarchive)|gist[[:space:]]+(create|edit|delete)|workflow[[:space:]]+(run|enable|disable)|run[[:space:]]+(rerun|cancel|delete)|label[[:space:]]+(create|edit|delete|clone)|(secret|variable)[[:space:]]+(set|delete))'
gh_re="${start}gh[[:space:]]+${gh_verbs}${end}"

# Any "gh api" call is blocked, whatever its arguments. Parsing them (method,
# fields, mutations, quoting) kept leaving bypasses, and task-loop needs no
# gh api once the lock is set: intake fetches with it in Phase 0, before the
# lock, and the review sessions read PRs and issues with gh pr view/diff and
# gh issue view.
gh_api_call() {
  printf '%s' "$cmd" | grep -Eq "${start}gh[[:space:]]+api([[:space:]]|\$)" && echo yes
}

blocked=""
if printf '%s' "$cmd" | grep -Eq "$git_re" || printf '%s' "$no_ro_stash" | grep -Eq "$stash_re"; then
  blocked="git command that commits, publishes, switches branches or discards changes"
elif printf '%s' "$cmd" | grep -Eq "$gh_re"; then
  blocked="gh command that changes something on GitHub"
elif [ -n "$(gh_api_call)" ]; then
  blocked="gh api call (all gh api calls are blocked; read PRs and issues with gh pr view, gh pr diff or gh issue view)"
fi

[ -z "$blocked" ] && exit 0

if [ "$mode" = "--always" ]; then
  echo "task-loop: blocked a $blocked. Review sessions never do this. Leave the change in the working tree and describe what you wanted to do in your round report." >&2
else
  echo "task-loop: blocked a $blocked while a task-loop run is active. Only the final step may commit, after the user says yes: first rm -f .task-loop/lock, then commit in a separate command. Stale lock from a crashed run? Run /task-loop abort or delete .task-loop/lock." >&2
fi
exit 2
