#!/bin/sh
# Install task-loop into ~/.claude (macOS / Linux / Git Bash on Windows).
set -eu
here=$(cd "$(dirname "$0")" && pwd)
dest="$HOME/.claude"

if [ "${1:-}" = "--uninstall" ]; then
  rm -rf "$dest/skills/task-loop"
  rm -f "$dest/agents/task-loop-reviewer.md"
  echo "Removed task-loop from $dest. Restart Claude Code."
  exit 0
fi

mkdir -p "$dest/skills" "$dest/agents"
rm -rf "$dest/skills/task-loop"
cp -R "$here/skills/task-loop" "$dest/skills/task-loop"
cp "$here/agents/task-loop-reviewer.md" "$dest/agents/task-loop-reviewer.md"

# The guard must be LF-only: with CRLF, sh exits 2 and the hook blocks every command.
guard="$dest/skills/task-loop/scripts/guard-git.sh"
tr -d '\r' < "$guard" > "$guard.tmp" && mv "$guard.tmp" "$guard"
chmod +x "$guard"

echo "Installed:"
echo "  $dest/skills/task-loop"
echo "  $dest/agents/task-loop-reviewer.md"

# Find dual-review: copied skill, --as-code-review takeover, or plugin install.
found=""
usable=""
list=$(mktemp)
{
  echo "$dest/skills/dual-review/SKILL.md"
  echo "$dest/skills/code-review/SKILL.md"
  find "$dest/plugins" -path '*dual-review*' -name SKILL.md 2>/dev/null || true
} > "$list"
while IFS= read -r f; do
  [ -f "$f" ] && grep -q "Mode: DISCOVER" "$f" || continue
  found=1
  grep -q '^disable-model-invocation: true' "$f" || usable=1
done < "$list"
rm -f "$list"

if [ -z "$found" ]; then
  echo "WARNING: dual-review not found (skill, --as-code-review, or plugin). task-loop needs it." >&2
elif [ -z "$usable" ]; then
  echo "WARNING: your dual-review has 'disable-model-invocation: true', so task-loop can't run it. Update dual-review." >&2
fi
if ! command -v gh >/dev/null 2>&1; then
  echo "NOTE: gh (GitHub CLI) not found. PR and issue intake will not work until it is installed and authenticated." >&2
fi
echo "Restart Claude Code, then run: /task-loop pr <number>"
