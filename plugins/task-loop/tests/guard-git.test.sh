#!/bin/sh
# Tests for the task-loop commit guard. Run from anywhere: sh tests/guard-git.test.sh
set -u
here=$(cd "$(dirname "$0")" && pwd)
root="$here/.."
guard="$root/skills/task-loop/scripts/guard-git.sh"
fail=0
pass=0

ok()  { pass=$((pass + 1)); }
bad() { fail=$((fail + 1)); echo "FAIL: $*"; }

NL=$(printf '\nx'); NL=${NL%x}
TAB=$(printf '\t')
CR=$(printf '\r')

# JSON string body, encoded the way Claude Code's hook input is (JSON.stringify):
# backslash, quote, tab and CR escaped; newlines become the two characters \n.
esc() {
  printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' -e "s/$TAB/\\\\t/g" -e "s/$(printf '\r')/\\\\r/g" |
    awk 'NR>1{printf "\\n"} {printf "%s", $0}'
}
json() { # $1 = command, $2 = description, $3 = cwd
  printf '{"session_id":"s","hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"%s","description":"%s"},"cwd":"%s"}' \
    "$(esc "$1")" "$(esc "${2:-Run command}")" "$(esc "${3:-/tmp}")"
}

check() { # $1 = expected exit, $2 = mode ("" or --always), $3 = command, $4 = description
  json "$3" "${4:-}" | CLAUDE_PROJECT_DIR="$repo" sh "$guard" $2 >/dev/null 2>&1
  got=$?
  if [ "$got" -eq "$1" ]; then ok; else bad "want $1, got $got [${2:-lock}] $(printf '%s' "$3" | tr '\n\t' '⏎→')"; fi
}

repo=$(mktemp -d)
nogit=$(mktemp -d)
empty_home=$(mktemp -d)
inst_home=$(mktemp -d)
proj=$(mktemp -d)
multi=$(mktemp -d)
trap 'rm -rf "$repo" "$nogit" "$empty_home" "$inst_home" "$proj" "$multi"' EXIT INT TERM
git -C "$repo" init -q

# --- always mode: blocked ---
for c in \
  'git commit -m "fix"' \
  'git add src/a.ts && git commit -m wip' \
  "git add src/a.ts${NL}git commit -m wip" \
  "cd app${NL}git push origin HEAD" \
  "git status${NL}git checkout -- src/a.ts" \
  "npm test${NL}git stash" \
  "git stash${NL}npm test" \
  "git${TAB}commit -m x" \
  'git -C /some/path commit --amend' \
  'git -C "/Users/me/My Projects/app" commit -m x' \
  'git -C C:\new\repo commit -m x' \
  'git --no-pager push origin HEAD' \
  'git -P commit -m x' \
  'git --git-dir .git commit -m x' \
  'git --work-tree . commit -m x' \
  'git push' \
  'git pull --rebase' \
  'git checkout main' \
  'git checkout -- src/a.ts' \
  'git switch -c tmp' \
  'git stash' \
  'git stash -u' \
  'git stash push -m tmp' \
  'git stash pop' \
  'git stash apply stash@{0}' \
  'git stash drop' \
  'git stash && npm test' \
  'git stash 2>/dev/null' \
  'git stash > /dev/null' \
  'git stash 2>&1 | tail -1' \
  "sh -c 'git stash'" \
  'git stash # save work' \
  'git restore src/a.ts' \
  'git reset --hard HEAD' \
  'git rebase -i main' \
  'git merge feature' \
  'git clean -fd' \
  'git branch -D old' \
  'git branch -df old' \
  'git branch --delete old' \
  'git branch --force main HEAD~1' \
  'cd app; git commit -am x' \
  '/usr/bin/git commit -m x' \
  'gh pr merge 12 --squash' \
  'gh pr comment 12 --body hi' \
  'gh pr review 12 --approve' \
  'gh pr checkout 12' \
  'gh pr update-branch 12' \
  'gh issue close 4' \
  'gh issue develop 4' \
  'gh repo sync' \
  'gh gist create notes.md' \
  'gh workflow run ci.yml' \
  'gh label create bug' \
  'gh secret set TOKEN' \
  'gh api -X POST repos/o/r/issues/1/comments -f body=x' \
  'gh api -XPOST repos/o/r/issues/1/comments' \
  'gh api --method PATCH repos/o/r/pulls/1' \
  'gh api repos/o/r/pulls/1/comments/99/replies -f body="Fixed"' \
  'gh api repos/o/r/issues/1/comments -F body=@reply.md' \
  'gh api repos/o/r/issues/1/comments --input body.json' \
  'gh api repos/o/r/issues/1/comments --raw-field body=x' \
  'gh api graphql -f query="mutation { addComment(input:{}) { clientMutationId } }"' \
  "gh api graphql -f query='mutation Reply(\$id: ID!) { addPullRequestReviewThreadReply(input:{}) { comment { id } } }'" \
  "gh api graphql -f query='mutation ResolveThread { resolveReviewThread(input:{}) { thread { id } } }'" \
  "gh pr view 1${NL}gh api repos/o/r/issues/1/comments -f body=x" \
  "gh api graphql -f query='${NL}mutation {${NL}  resolveReviewThread(input: {threadId: \"T\"}) { thread { id } }${NL}}'" \
  "gh api graphql -f query='${NL}mutation ReplyToThread(\$id: ID!) {${NL}  addPullRequestReviewThreadReply(input: {}) { comment { id } }${NL}}'" \
  "gh api graphql --input - <<'EOF'${NL}{\"query\":\"mutation { addComment(input:{}) { clientMutationId } }\"}${NL}EOF" \
  "gh api \\${NL}  --method POST \\${NL}  repos/o/r/issues/1/comments \\${NL}  -f body=x" \
  "gh api \\${NL}  -X POST repos/o/r/issues/1/comments \\${NL}  -f body=x" \
  "gh api repos/o/r/pulls/1/comments/99/replies \\${NL}  -f body=\"Fixed\"" \
  'gh api repos/o/r/pulls/1/comments/99/replies -f body="Fixed: the graphql resolver now handles nulls"' \
  'gh api repos/o/r/issues/1/comments -f body="use -X GET for that"' \
  "gh api 'repos/o/r/issues/1/comments?a=1&b=2' -f body=x" \
  "gh api --method 'DELETE' repos/o/r/issues/comments/1" \
  "git -C /some/path \\${NL}  commit -m x" \
  "git \\${NL}commit -m x" \
  'gh api graphql -F n=1 -f query="query { viewer { login } }"' \
  "gh api graphql -f owner=o -f name=r -F number=1 -f query='query(\$owner: String!) { repository(owner: \$owner) { id } }'" \
  'gh api repos/o/r/pulls/1/comments' \
  'gh api --method GET repos/o/r/pulls -f per_page=100' \
  'gh api -X GET search/issues -f q=bug' \
  "gh api 'repos/o/r/issues?a=1&b=2'" \
  "# Reply to the reviewer's thread${NL}gh api repos/o/r/pulls/1/comments/99/replies -f body='Fixed in abc123'" \
  "echo don\\'t; gh api repos/o/r/issues/1/comments -f body='x'" \
  "Q='mutation { addComment(input:{}) { clientMutationId } }'${NL}gh api graphql -f query=\"\$Q\"" \
  'gh api repos/o/r/issues/1/comments -fbody=x' \
  'sh -c "gh api repos/o/r/issues/1/comments -f body=x"' \
  'gh api graphql -F query=@reply.graphql' \
  "gh api repos/o/r/pulls/1/comments/99/replies \`${NL}  -f body=\"Fixed\"" \
  "gh api repos/o/r/pulls/1/comments/99/replies \`${CR}${NL}  -f body=\"Fixed\"" \
  "gh api repos/o/r/pulls/1/comments/99/replies \\${CR}${NL}  -f body=x" \
  "git -C x \`${NL}  commit -m x" \
  "git -C x \`${CR}${NL}  commit -m x" \
  "git -C x \\${CR}${NL}  commit -m x" \
  "git status${CR}${NL}git commit -m x" \
  "git \`${NL}  push origin HEAD"
do check 2 --always "$c"; done

# --- always mode: allowed ---
for c in \
  'git status --porcelain' \
  'git status --short' \
  "git status${NL}git diff --stat" \
  'git diff abc123' \
  'git diff abc123 --stat' \
  'git diff --cached' \
  'git log --oneline -15' \
  'git log --format=%s abc..HEAD' \
  'git show HEAD:src/a.ts' \
  'git ls-files --others --exclude-standard' \
  'git rev-parse HEAD' \
  'git rev-parse --verify abc123' \
  'git merge-base main HEAD' \
  'git symbolic-ref --short refs/remotes/origin/HEAD' \
  'git stash create' \
  'git stash list' \
  'git stash show -p' \
  "git stash create${NL}git diff abc" \
  'git add -N new.ts' \
  'git branch --show-current' \
  'git branch -vv' \
  'git branch --merged main' \
  'git blame -L 10,20 src/a.ts' \
  'git fetch origin' \
  'npm run check' \
  'cargo test --workspace' \
  'grep -rn "checkout" src/' \
  'echo committed > /dev/null' \
  'ls C:\new\table' \
  'gh pr view 12 --json reviews' \
  'gh pr diff 12' \
  'gh pr list' \
  'gh issue view 4 --json body' \
  'gh repo view --json owner,name' \
  'gh run view 123' \
  "gh pr view 1 \\${NL}  --json reviews" \
  "printf 'a\\\\nb'" \
  "gh pr view 1 \`${NL}  --json reviews" \
  "gh pr view 1 \`${CR}${NL}  --json reviews" \
  "v=\`git rev-parse HEAD\`${NL}echo \$v" \
  'grep -rn "gh api" src/ || true' \
  'cat legit.commit.log'
do check 0 --always "$c"; done

# --- the description field never causes a block ---
check 0 --always 'git diff HEAD' 'See what git checkout would discard'
check 0 --always 'git status' 'Before git commit, check status'
check 2 --always 'git commit -m x' 'Harmless description'

# --- lock mode ---
check 0 "" 'git commit -m "no lock yet"'
mkdir -p "$repo/.task-loop" && echo "t1" > "$repo/.task-loop/lock"
check 2 "" 'git commit -m "locked"'
check 2 "" "git add a${NL}git commit -m locked"
check 2 "" 'git push'
check 0 "" 'git stash create'
check 0 "" 'git status'
check 0 "" 'rm -f .task-loop/lock'
rm -f "$repo/.task-loop/lock"
check 0 "" 'git commit -m "lock released"'

# --- reviewer recognised by agent_type (plugin install: no frontmatter hook, no --always) ---
agent_json() { # $1 = command, $2 = agent_type
  printf '{"session_id":"s","hook_event_name":"PreToolUse","tool_name":"Bash","tool_input":{"command":"%s"},"cwd":"/tmp","agent_id":"a1","agent_type":"%s"}' "$(esc "$1")" "$2"
}
for at in "task-loop:task-loop-reviewer" "task-loop-reviewer"; do
  agent_json 'git commit -m x' "$at" | CLAUDE_PROJECT_DIR="$nogit" sh "$guard" >/dev/null 2>&1
  if [ $? -eq 2 ]; then ok; else bad "agent_type $at without lock should block commit"; fi
  agent_json 'git stash create' "$at" | CLAUDE_PROJECT_DIR="$nogit" sh "$guard" >/dev/null 2>&1
  if [ $? -eq 0 ]; then ok; else bad "agent_type $at should allow git stash create"; fi
done
for at in "dual-review:dual-reviewer" "Explore" "my-task-loop-reviewer-helper"; do
  agent_json 'git commit -m x' "$at" | CLAUDE_PROJECT_DIR="$nogit" sh "$guard" >/dev/null 2>&1
  if [ $? -eq 0 ]; then ok; else bad "agent_type $at without lock should allow"; fi
done

# --- lock mode outside a git repo never blocks ---
json 'git commit -m x' | CLAUDE_PROJECT_DIR="$nogit" sh "$guard" >/dev/null 2>&1
if [ $? -eq 0 ]; then ok; else bad "non-repo should allow"; fi

# --- lock mode: lock in the repo of the hook input's cwd, project dir elsewhere ---
mkdir -p "$multi/app"
git -C "$multi/app" init -q
mkdir -p "$multi/app/.task-loop" && echo t > "$multi/app/.task-loop/lock"
json 'git commit -m x' '' "$multi/app" | CLAUDE_PROJECT_DIR="$multi" sh "$guard" >/dev/null 2>&1
if [ $? -eq 2 ]; then ok; else bad "lock in cwd repo (project dir is a non-repo parent) should block"; fi
json 'git commit -m x' '' "$multi/app/src" | CLAUDE_PROJECT_DIR="$multi" sh "$guard" >/dev/null 2>&1
if [ $? -eq 0 ]; then ok; else bad "cwd that doesn't exist must not block"; fi
mkdir -p "$multi/app/src"
json 'git commit -m x' '' "$multi/app/src" | CLAUDE_PROJECT_DIR="$multi" sh "$guard" >/dev/null 2>&1
if [ $? -eq 2 ]; then ok; else bad "cwd in a subfolder of the locked repo should block"; fi
json 'git commit -m x' '' "$nogit" | CLAUDE_PROJECT_DIR="$multi" sh "$guard" >/dev/null 2>&1
if [ $? -eq 0 ]; then ok; else bad "unlocked cwd and non-repo project dir should allow"; fi

# --- the hook commands exactly as written in the frontmatter ---
hookcmd() { sed -n "s/^ *command: '\(.*\)'\$/\1/p" "$1"; }
skill_cmd=$(hookcmd "$root/skills/task-loop/SKILL.md")
agent_cmd=$(hookcmd "$root/agents/task-loop-reviewer.md")
if [ -n "$skill_cmd" ] && [ -n "$agent_cmd" ]; then ok; else bad "hook command not found in frontmatter"; fi

for hc in "$skill_cmd" "$agent_cmd"; do
  # not installed anywhere: must allow, never block everything
  json 'ls -la' | HOME="$empty_home" CLAUDE_PROJECT_DIR="$nogit" sh -c "$hc" >/dev/null 2>&1
  if [ $? -eq 0 ]; then ok; else bad "missing guard must allow: $hc"; fi
done

mkdir -p "$inst_home/.claude/skills"
cp -R "$root/skills/task-loop" "$inst_home/.claude/skills/task-loop"
json 'git push' | HOME="$inst_home" CLAUDE_PROJECT_DIR="$nogit" sh -c "$agent_cmd" >/dev/null 2>&1
if [ $? -eq 2 ]; then ok; else bad "installed in ~/.claude: reviewer hook should block git push"; fi

git -C "$proj" init -q
mkdir -p "$proj/.claude/skills" "$proj/.task-loop"
cp -R "$root/skills/task-loop" "$proj/.claude/skills/task-loop"
echo t > "$proj/.task-loop/lock"
json 'git commit -m x' | HOME="$empty_home" CLAUDE_PROJECT_DIR="$proj" sh -c "$skill_cmd" >/dev/null 2>&1
if [ $? -eq 2 ]; then ok; else bad "installed in project .claude: skill hook should block commit under lock"; fi

# --- line endings: the guard must be LF-only ---
if grep -q "$(printf '\r')" "$guard"; then bad "guard-git.sh has CRLF line endings"; else ok; fi

echo "passed: $pass, failed: $fail"
[ "$fail" -eq 0 ]
