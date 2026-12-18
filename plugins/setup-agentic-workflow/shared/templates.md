# Artifact skeletons

Section skeletons only. Fill every bracketed field from the repository and the
user's answers, delete sections that do not apply, and never ship a placeholder.
Reuse an existing file's headings instead of imposing these on a repository that
already has a working arrangement.

Every line in an instruction file (`AGENTS.md`, `CLAUDE.md`, `REVIEW.md`) is
read in every session, so each one has to earn its place:

- Only what an agent can't learn from the code. No folder tour or list of what
  each directory does: agents read the tree, and a description of it goes stale.
- A rule carries its reason: "use the auth helper in API routes, because it
  refreshes expired tokens", not "IMPORTANT: always use the auth helper". The
  reason also tells the agent where the rule doesn't apply.
- Plain sentences. No IMPORTANT or MUST in capitals (they get applied too
  broadly), no "think hard" or "be thorough" (that is the effort setting).
- No step-by-step procedures: state the goal; a real procedure, such as a
  release, belongs in a skill.
- Nothing a linter, formatter, hook or CI already enforces, and no fix for a
  past model's mistake unless it still happens.
- A rule that must never be broken is enforced by a deny rule, a hook or CI,
  and keeps one plain sentence here, because sessions that don't load the
  repository's settings (cloud threads) still read the instructions.

## Root `AGENTS.md`

```markdown
# Working agreement

## Mission and scope
[What the product does. What is explicitly out of scope.]

## Source of truth
[Ordered list: which document wins when two disagree. Mark plans as plans
(a roadmap, proposed changes); they rank below specs and code.
For UI: the design source (Figma URL / DESIGN.md / tokens) and whether code
or design wins on conflict.]

## Map
Only what the code doesn't show. No row per folder.
| What | Where | Why an agent needs it |
| --- | --- | --- |
| [Requirements / spec] | [docs/prd.md] | [wins over code comments on conflict] |
| [Accepted decisions] | [docs/adr/] | [why X is done the hard way] |
| [Service reached only indirectly] | [called by URL from src/jobs/sync.ts] | [not in this repo; owned by <team>] |
| [Area with its own check] | [relative/path] | [run `<command>`; the root gate skips it] |
| Design | [Figma URL or design/DESIGN.md] | [UI source of truth; consult before UI changes] |

One Design row per UI project when their designs differ.

In a monorepo, link each in-scope package's instructions from this table so
the link breaks when a package moves:
`| API package | [packages/api](packages/api/AGENTS.md) | [its own checks and constraints] |`

## Working rules
- Inspect before editing; preserve unrelated and untracked work.
- Confirm before any destructive action.
- State expected evidence before implementing.
- Keep changes focused on the requested scope.
- For a behaviour change, write the test that defines done before the code
  and keep it unchanged while implementing, because a test written after the
  code tends to test what the code does. Prefer end-to-end, property, or (for a
  refactor or migration) old-versus-new output tests.
- When review or an incident misses a bug, also add what the reviewer lacked:
  a rule here [or in REVIEW.md, if it exists], or a new check.

## Boundaries
Do not edit without asking: [this repository's actual secrets and env files,
generated output, lockfiles, vendored code, migrations, CI workflows,
infra/deploy and production config paths].
Human review required: [paths where a mistake costs most here, e.g. auth,
billing, CI and release workflows, installers or updaters]. An agent's or AI
reviewer's approval does not count for these.
[Only if the user states it: which of these need two reviewers. They go in
CODEOWNERS too, so the author can't choose the tier.]
[When guardrails wrote deny rules: "Irreversible commands and secret files are
denied in `.claude/settings.json`; don't work around a denial, say what you
needed."]
Shared contracts (omit when none): [OpenAPI / proto / schema / shared types
path] — owned by [project], used by [projects]. Before changing one, ask and
name every consumer it affects.

## Checks
[The single command, how to install what it needs, and what it does not cover.
The local run/dev command, if one exists, labelled as not part of the gate.
Done means: [the command] passes[, and for a change in runtime behaviour the
steps in `.claude/skills/verify/SKILL.md` were followed].]

## Handoff
[Where session state is recorded and what must be filled in.]
```

## Per-project `AGENTS.md` (monorepo)

Only what differs from the root file. Do not restate shared rules.

```markdown
# [project name]

## Purpose and boundary
[What this project owns, and what it must not change.]

## Checks
[Command runnable from this directory, plus anything the root command skips.]

## Constraints
[Platform, runtime, or data constraints specific to this project.]
```

## Root `CLAUDE.md`

```markdown
@AGENTS.md

[Claude-specific rules only, if any. Otherwise the import alone is enough.]
```

For an existing `.claude/CLAUDE.md`, the import is `@../AGENTS.md`.

Per-project `CLAUDE.md` (monorepo, Claude target): `@AGENTS.md` only, importing
that project's own file. Root rules already load from the parent directory.

## Root `REVIEW.md` (only when the team uses AI review)

Read by Claude Code's Code Review (repository root only) and by `/dual-review`.
Only rules that change review behavior; project context stays in AGENTS.md.
Under ~40 lines: length dilutes the rules that matter. Every line must be true
of this repository: no rule the check command already enforces, no path that
does not exist, no generic stack checklist. A rule a linter can enforce belongs
in lint config instead. In a monorepo, add a `## <project path>` section only
for a project with its own rules.

```markdown
# Review instructions

## What Important means here
[The failures that cost most in this repository, e.g. wrong results from
<core module>, data crossing <trust boundary>, migrations that block rollback.]
Style, naming and refactoring are Nit at most.

## Do not report
- Anything `[check command]` already enforces: [lint, format, types].
- [Generated, vendored and lockfile paths that exist here.]

## Always check
- [Repository rule no linter can enforce, tied to a path that exists.]
- [When <area> changes, check <what broke there last time>: only from an
  incident, revert or review the user or the history names.]
- Changes under [Human review required paths from AGENTS.md]: say in the
  summary that a person must review them.

## Evidence and reporting
- Behavior claims cite `path:line` and a concrete scenario, never a guess
  from a name.
- Flag the class of a bug: list every instance, not only the first.
- Mark bugs this change did not introduce as Pre-existing.
- At most five Nits; count the rest in the summary.
- After the first review, report Important findings only.
- Open the summary with the count of findings by severity, or with
  "No blocking issues."
```

## `.github/pull_request_template.md` (GitHub, none present)

Look for an existing template first (`.github/`, `.github/PULL_REQUEST_TEMPLATE/`,
`docs/`, repository root); add missing sections to it only if the user agrees.

```markdown
## What and why
[One or two lines; link the issue.]

## Testing
[Commands run and their result; screenshots for UI. "Not run: <why>" is an answer.]

## Risk
[What could break, who would notice, and which Human review required paths it touches.]

## How to revert
[Revert the commit, turn off the flag, or roll back the migration; or why it cannot be undone.]
```

`CODEOWNERS` only with owner handles the user gives; never invent them. It
covers what decides how agents work and what counts as passing, plus the Human
review required paths, listing only paths that exist:

```text
/.github/            @[org/team]
/.claude/            @[org/team]
/[check script]      @[org/team]
/[tests/acceptance/] @[org/team]
/[package.json, tsconfig.json, Cargo.toml, ...]  @[org/team]
/[Human review required path]  @[org/team]
```

Code owner review blocks a merge only once branch rules require it, and branch
rules are a repository setting: recommend them in the report, never apply them.
The list for the default branch (and every other branch that deploys): require
a pull request; require the CI job that runs the gate, by name; require code
owner review (skip when the user works alone and a merge doesn't deploy by
itself); require resolved conversations and an up-to-date branch; dismiss
approvals when new commits arrive; apply to admins, with nobody on the bypass
list. Test it with a pull request that breaks a test on purpose: it must not
merge. Deploy keys belong in a GitHub environment only the default branch can
use. Private repositories need a paid GitHub plan for branch rules, code owners
and environments.

## `ROADMAP.md` (only when the user wants one)

Only the milestones the user names, in their order: nothing invented, split,
reordered or estimated. Under ~40 lines; detail lives in the specs and issues
it links. The owner changes scope and order; an agent changes only Status, and
only once a milestone's Done when is verified.

```markdown
# Roadmap

A plan, not a spec: [code / specs path] wins on conflict. Work toward the
milestone marked `now`; later ones only when asked.

| # | Milestone | Done when | Status | Spec |
| --- | --- | --- | --- | --- |
| 1 | [goal, one line] | [observable exit: a check, a demo, a metric] | [done / now / next / later] | [openspec/changes/<id> or issue; drop the column when none] |

## Not planned
[What the owner ruled out, so agents do not build it.]

## Open questions
[Undecided items blocking a milestone; omit when none.]
```

## `docs/HANDOFF.yaml`

Snapshot, not log. Terse values, references not content, hard cap ~40 lines.

```yaml
goal: [one line: what this stretch of work delivers; its ROADMAP.md milestone, if any]
done:
  - [sha or path] [one line, with evidence: test name / check passed]
wip: [what is half-done, where — path:line, what is red]
blocked: [null, or what and why]
next: [one bounded, independently verifiable task]
decisions:
  - [choice made and why, or link to ADR]
refs: [relevant/paths, docs/ADR-n.md]
checks:
  gate: [the single command]
  last: [pass | fail: what | not run: why] [YYYY-MM-DD]
platforms: [actually exercised; compilation alone does not count]
```

Do not rewrite a completed handoff or refresh its dates because setup ran again.

## Living-handoff rule (for `AGENTS.md` → Handoff section)

```markdown
## Handoff
`docs/HANDOFF.yaml` is the state that survives a context reset. Update it after
every verified step and before any long or risky one: snapshot, not log; refs
not content; under 40 lines; `next` always set. History is in git.
```

## Lite persistence without hooks (team without the plugin)

Add the import to root `CLAUDE.md` so the snapshot loads with the instructions:

```markdown
@AGENTS.md
@docs/HANDOFF.yaml
```

Loaded at session start; whether Claude re-reads it after compaction is not
guaranteed, so it is weaker than the hooks below. Codex: put "read
`docs/HANDOFF.yaml` before starting" in the AGENTS.md Handoff section.

## `.claude/settings.json` hooks (team-wide, only on request)

Same behaviour as the `setup-agentic-workflow` plugin, for contributors without it.
`hooks/*.sh` are the plugin's scripts copied into `.claude/hooks/`.

```json
{
  "hooks": {
    "SessionStart": [{ "hooks": [{ "type": "command", "command": "sh .claude/hooks/handoff-inject.sh" }] }],
    "PostToolUse": [{ "matcher": "Edit|Write|MultiEdit|NotebookEdit|Bash",
      "hooks": [{ "type": "command", "command": "sh .claude/hooks/handoff-counter.sh" }] }],
    "Stop": [{ "hooks": [{ "type": "command", "command": "sh .claude/hooks/handoff-stop.sh" }] }]
  }
}
```

## `.claude/settings.json` deny rules (guardrails, Claude Code)

Only for what can't be taken back if Claude gets it wrong once: wrong code can be
reverted, discarded uncommitted work or a leaked key can't. Every entry must
match something that exists here; merge into the existing file, keep every
existing key, and add the deny list last, in one edit. Deny rules are checked
before auto mode's classifier, so a matching call never runs.

```json
{
  "permissions": {
    "deny": [
      "Read(/.env)",
      "Read(/[each other ignored secret file found at the root])",
      "Read([name of an ignored secret file that also exists below the root])",
      "Bash(git * --hard*)",
      "Bash(git checkout -- *)",
      "Bash(git stash drop *)",
      "Bash(git clean *)",
      "Bash(git restore *)",
      "Bash(gh pr merge *)",
      "Bash(gh api *merge*)",
      "Bash([this repository's publish, deploy or delete command] *)",
      "Edit(/[check script])",
      "Edit(/.claude/hooks/**)",
      "Edit(/.claude/settings*.json)",
      "Edit(/[tests/acceptance]/**)"
    ]
  }
}
```

`/x` is relative to the repository root and matches only there; a name without
a slash matches at any depth. `.env.production` needs its own line. Claude Code
reads this file from the folder it was started in, so start it at the root.
Bash rules match the command text only: `git checkout .` or `sh -c '…'` slips
past `git checkout -- *`, and a Read rule stops `cat .env` but not `grep -r` or
a script. The `Edit` lines protect the checks from the agent being checked;
after them, edits to those files are the user's (a later setup run included).

## `.claude/hooks/check-on-stop.sh` (cloud sessions, only on request)

Runs the gate when Claude tries to stop in a cloud session and sends failures
back. Locally it does nothing: there hooks run outside the sandbox, and the
user is there to run the checks. Copy as is, with `[gate]` replaced by the
single check command (the braces keep the log redirect on all of it when it
chains several steps).

```sh
#!/bin/sh
# Cloud sessions only.
[ "$CLAUDE_CODE_REMOTE" = "true" ] || exit 0
cd "$CLAUDE_PROJECT_DIR" || exit 2
log="${TMPDIR:-/tmp}/check-on-stop.log"
tries="${TMPDIR:-/tmp}/check-on-stop.tries"

# Checks pass: Claude may stop.
if { [gate]; } >"$log" 2>&1 </dev/null; then
  rm -f "$tries"; exit 0
fi

# Still failing after three tries: let Claude stop, and say so.
echo try >>"$tries"
if [ "$(wc -l <"$tries")" -gt 3 ]; then
  rm -f "$tries"
  echo '{"systemMessage": "The checks are still failing after three tries."}'
  exit 0
fi

# Show Claude what failed and send it back to work.
echo "[gate] failed:" >&2
tail -n 80 "$log" | tail -c 8000 >&2
echo "If a check is wrong or you can't reach something, don't work around it. Say what's blocking you." >&2
echo "Checks failed"
exit 2
```

Exit 0 lets Claude stop, exit 2 feeds stderr back and keeps it working; any
other code marks the hook as broken and Claude simply finishes. Keep the last
`echo`: with empty stdout and "no such file" on stderr, Claude Code reports a
missing script instead of a failed check. Hooks are cancelled after ten
minutes; a gate that may run longer gets `"timeout": <seconds>` or moves its
slow part to CI. Register it next to any existing Stop hook:

```json
{
  "hooks": {
    "Stop": [{ "hooks": [{ "type": "command",
      "command": "sh \"$CLAUDE_PROJECT_DIR/.claude/hooks/check-on-stop.sh\"" }] }]
  }
}
```

## `.claude/skills/verify/SKILL.md` (a runnable app, only on request)

How to check a change by running the project as a user would. It must work
from a fresh clone, without a screen, with test data only.

```markdown
---
name: verify
description: Check a change in [project] by running it as a user would, from a fresh clone, with test data. Use after a change in runtime behaviour, before saying it works.
---

# Verify

1. Install: `[exact command]`
2. Start what it needs: `[database / services, guarded so a running one is reused]`
3. Load test data: `[seed command]`; never real or customer data.
4. Start the app headless: `[command]`; it is ready when `[log line / URL / health check]`.
5. For the change: exercise the changed part, try something that should fail,
   and show the output or a screenshot ([headless browser / curl / CLI call]).
6. Stop what you started: `[command]`.

Slow or flaky: [steps and why, from following it once].
```

Follow it once yourself in a fresh clone and fix every step that breaks before
committing it.

## Report: settings only the user can change

Never written by setup; listed in the final report with a one-line reason each,
only those that apply. Check each against the installed Claude Code version
(`claude --version`, `/help`); they come from Anthropic's December 2026 guidance.

- `/doctor prompt-audit`: proposes instruction lines the current model no longer
  needs; rerun after each model change. `/context` shows what the instructions
  cost.
- `/permissions` (see "Recently blocked") and `.claude/settings.local.json`:
  remove broad allow rules such as `Bash(*)` or `Bash(python*)`; a specific allow
  rule like `Bash(git push *)` bypasses auto mode's classifier, even for
  `--force`. To make pushes ask, put `Bash(git push *)` in `permissions.ask` in
  personal settings, not the repository's.
- `/auto-mode-setup`, or `autoMode` in `~/.claude/settings.json`: trusted orgs
  and hosts in `environment`, plus `allow`, `soft_deny` and `hard_deny`; keep
  `"$defaults"` in each list or it replaces the defaults. `claude auto-mode
  critique` reviews the result.
- Personal deny rules for keys outside the repository: `Read(~/.ssh/**)`,
  `Read(~/.aws/**)`.
- `/sandbox`, or in `~/.claude/settings.json`: `"sandbox": {"enabled": true,
  "failIfUnavailable": true, "allowUnsandboxedCommands": false,
  "autoAllowBashIfSandboxed": false, "credentials": {"envVars": [{"name":
  "<TOKEN>", "mode": "deny"}]}}`. Never put the test runner or `docker *` in
  `excludedCommands`. Linux and WSL2 need `bubblewrap` and `socat`; native
  Windows has no sandbox. Not a security boundary: commands still read much of
  the machine.
- Cloud environment (when the user runs cloud sessions): Limited network with
  only the domains the checks need, a setup script under about five minutes
  that installs tools, test values as environment variables (Claude can read
  them), real keys only as network secrets with the smallest scope. Protect the
  default branch first: GitHub sees the user as the pusher. Cloud sessions and
  Projects threads don't get `~/.claude/settings.json`, and threads don't load
  the repository's deny rules or hooks, so CI and review catch what they miss.
- `/install-github-app`, branch rules (see CODEOWNERS above), and Claude Code's
  Code Review or `/code-review` on every pull request.
- Every few weeks: `/recurring-bugs`, to turn problems that keep coming back in
  review into tests, lint rules or `REVIEW.md` lines.
