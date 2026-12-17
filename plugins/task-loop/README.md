# task-loop

A Claude Code skill (and plugin) that takes a task through plan → implement → clean-context review rounds → "ready to commit", and then **asks you** before committing. It builds on [dual-review](../dual-review/README.md), from the same marketplace.

```
/task-loop pr 123            # address unresolved review comments on PR #123
/task-loop issue 45          # implement a GitHub issue
/task-loop PROJ-812          # Jira issue (needs the Atlassian MCP in Claude Code)
/task-loop "add email validation to the signup form"
/task-loop pr 123 --depth quick --worktree
```

Installed as a plugin, the command is `/task-loop:task-loop` (or `/task-loop` when no other command has that name).

## Flow

```
preflight → intake → plan → choose depth → implement → checks
  → review rounds  each in a NEW fresh session; what runs depends on the depth
  → manual         only if needed: Claude gives you steps and waits for your result
  → summary + proposed commit message → "Commit?" (never pushes)
```

### Depth

After the plan, task-loop recommends a review depth from what the change touches and asks you to confirm or pick another. Pass `--depth` to skip the question; in an unattended run it takes the recommendation.

| Depth | Round 1 | Round 2 | Later rounds | For |
|---|---|---|---|---|
| `quick` | dual-review, quick | only to re-check unverified changes | none | docs, tests, renames, nit-level PR comments, small local fixes |
| `standard` | dual-review, standard | `/code-review medium` | a quick dual-review, only if code-review changed code | most features and bug fixes |
| `deep` | dual-review, deep | dual-review, deep + `/code-review high` | the same, while a round leaves unverified changes (max 3 rounds by default) | auth, payments, keys or crypto, on-chain code, migrations, CI, installers, concurrency, 1,000+ lines |

The recommendation is `deep` for anything on that list, `quick` for docs, tests and small local edits under ~200 lines, and `standard` otherwise.

- **Clean sessions.** Each review round is a new `task-loop-reviewer` subagent. It starts with an empty context: no conversation history, no implementation notes, only `task.md` (what was asked) and the diff. It never runs as a fork, because a fork would inherit the author's conversation.
- **Inside a round.** dual-review runs as `/dual-review <base> --fix --depth <level>` with `task.md` as the focus note, so it covers exactly the task's changes, at task-loop's depth rather than its own risk-based pick, applies the agreed fixes and verifies them with its own fresh reviewers. Nesting is main → task-loop-reviewer → dual-reviewer, two of the three levels Claude Code allows by default. `/code-review` runs after dual-review, on the tree that already includes its fixes.
- **No wasted rounds.** A round whose only changes are dual-review's verified fixes reports `VERIFIED` and doesn't trigger another round. Only unverified changes (code-review fixes, or a dual-review verify that didn't approve) report `FIXED` and get a follow-up round.
- **Main session** = the orchestrator that plans and implements. It doesn't override reviewer fixes, except when one contradicts a requirement. Then it asks you.
- **Manual checks.** If the plan says something can't be verified automatically (UI, device or emulator, external service, secrets), Claude stops and asks you to run it before the last planned round, so any fix for what you find gets reviewed too. At `quick` it asks after round 1 and re-reviews a fix with one more quick round.
- **No surprise commits.** While a run is active, a hook blocks `git commit/push/pull/merge/rebase/reset/checkout/switch/restore/clean`, `git stash` except the read-only `create|list|show` (dual-review snapshots with `git stash create`), branch deletion and moves, every `gh api` call (task-loop's only `gh api` call, in intake, runs before the lock), and `gh pr|issue|release|repo|gist|workflow|run|label|secret|variable` write subcommands. Multi-line commands are understood, including bash `\` and PowerShell backtick line continuations, in both the main session and the reviewer. It sees only Bash/PowerShell commands: MCP writes (Jira, GitHub connectors) are covered by the skill's instructions, not by the hook. At the end, Claude asks. Only on your yes does it release the lock and commit the task's files, listed explicitly. It never pushes.
- **Where the time goes.** Every phase and round is timed in `.task-loop/<id>/timings.log`, and the final summary shows a table: intake, plan, implement, each review round, manual check (mostly your time), final. Use it to pick depths.
- **Models.** At `quick`, the review session and both dual-review reviewers run on `sonnet`. At `standard` and `deep` they use their default models, normally your session's. `--models a,b` overrides dual-review's two reviewers at any depth.
- **Worktree mode.** `--worktree` creates `.claude/worktrees/task-loop-<id>` from your current commit (or checks out the PR branch there), moves the session into it with Claude Code's EnterWorktree tool, and runs everything there, review sessions included. Your main checkout stays free while a long run works. A fresh worktree has no gitignored files such as `.env`; task-loop tells you if the checks need them. At the end it tells you the branch and offers to leave the worktree; it never deletes it without asking.
- **Device check first.** If you have a skill that runs the app on a device, emulator or simulator, the manual-check phase uses it first and asks you only for what it couldn't verify.
- **Resumable.** State lives in `.task-loop/<id>/` (`task.md`, `plan.md`, `impl.md`, `review-N.md`, `manual.md`, `summary.md`, `state.md`). On the first run in a repo, the skill adds `.task-loop/` to `.git/info/exclude` (local, not committed), so it never shows up in `git status`.

## Requirements

- A recent Claude Code: `/code-review` must be invocable by Claude (v2.1.246+), and nested subagents must be on (the default).
- [dual-review](../dual-review/README.md) 2.3.0 or later: earlier versions set `disable-model-invocation: true`, which stops Claude from invoking it. Every install mode works: copied skill, plugin (`dual-review:dual-review`), or `--as-code-review`. In the last case task-loop reaches the bundled review through its `/review` alias. The installer warns if dual-review is missing or still has the flag.
- `gh`, authenticated, for PR and issue sources.
- Windows: Git for Windows. Claude Code runs hook commands through Git Bash.

## Install

### As a plugin (recommended)

task-loop is a plugin in the `gmust-plugins` marketplace, and it depends on the dual-review plugin from the same marketplace (installed with it):

```
/plugin marketplace add Gmust/setup-agentic-workflow-plugin
/plugin install task-loop@gmust-plugins
```

Update later with `/plugin marketplace update gmust-plugins`, then `claude plugin update task-loop@gmust-plugins`. In the plugin, the commit guard is a plugin hook (`hooks/hooks.json`), because plugin agents can't carry their own hooks; it recognises review sessions by their agent type.

### Standalone (copies into `~/.claude`)

```sh
./install.sh            # macOS / Linux / Git Bash
./install.sh --uninstall
```
```powershell
powershell -ExecutionPolicy Bypass -File install.ps1
powershell -ExecutionPolicy Bypass -File install.ps1 -Uninstall
```

This copies `skills/task-loop` to `~/.claude/skills/` and `agents/task-loop-reviewer.md` to `~/.claude/agents/`. Restart Claude Code afterwards. A project-level copy (`<repo>/.claude/skills/task-loop` plus `<repo>/.claude/agents/task-loop-reviewer.md`) works too; the hook looks there first.

Switching from the standalone install to the plugin: run `./install.sh --uninstall` first, so you don't end up with two `/task-loop` commands.

`guard-git.sh` must have LF line endings. `.gitattributes` enforces that for clones, and both installers strip CR. With CRLF, `sh` fails with exit 2, and a hook that exits 2 blocks every command. If the guard file is missing, the hook allows everything rather than blocking everything.

## Options

| | |
|---|---|
| `--depth quick\|standard\|deep` | Review depth (see Depth). Without it, task-loop recommends one after the plan and asks. |
| `--models a,b` | Models for dual-review's reviewers A and B, e.g. `opus,sonnet`. Default: `sonnet,sonnet` at quick, the agents' defaults otherwise. |
| `--worktree` | Work in `.claude/worktrees/task-loop-<id>` instead of your checkout (see Worktree mode). |
| `--confirm-plan` | Always stop after the plan for your OK. Without it, Claude stops only for costly open questions or hard-to-undo steps (migrations, deletions, API breaks, major upgrades). |
| `--max-rounds N` | Total review rounds; overrides the depth's default (quick 2, standard 3, deep 3). Minimum 1. |
| `resume [id]` | Continue a run from its last finished phase. |
| `abort [id]` | Stop a run, release the commit lock, and leave the working tree as is. |

## Troubleshooting

- **"blocked … while a task-loop run is active"** with no run going: a crashed run left `.task-loop/lock`. Run `/task-loop abort` or delete the file.
- **Round report says BLOCKED: nested subagents disabled.** You have `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH=1`. Raise it to 2 or more, or let Claude fall back to running `/dual-review` from the main session.
- **Stops in preflight with "dual-review not found".** It isn't installed, or your version still has `disable-model-invocation: true`. Update dual-review (or delete that line from its `SKILL.md`) and restart Claude Code.
- **"code-review unavailable"** in round 2. You set `skillOverrides: { "code-review": "user-invocable-only" }`. Remove that override, or run `/code-review` yourself before committing.
- **`/code-review` without a level now uses `medium` or `high`.** task-loop passes an effort level to `/code-review`, and Claude Code reuses the last level for later runs where you don't type one. Type the level you want, e.g. `/code-review low`, to reset it.
- **A run still takes too long.** Pick a lower depth at the question, pass `--depth quick`, or cap the rounds with `--max-rounds 1`.
- **Why not `isolation: worktree` for the reviewer?** A worktree branches from the default branch and wouldn't contain your uncommitted changes. The reviewer has to work on the same tree, which is why the orchestrator never edits while a review round runs.

## Tests

```sh
sh tests/guard-git.test.sh
```
