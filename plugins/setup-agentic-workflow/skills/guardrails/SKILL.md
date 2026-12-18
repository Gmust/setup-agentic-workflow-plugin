---
name: guardrails
description: "Add deny rules to a repository's .claude/settings.json for what an agent can't take back: reading ignored secret files, discarding uncommitted work (reset --hard, checkout --, clean, restore, stash drop), merging pull requests, and this repository's own publish, deploy and delete commands; protect the check script, hooks, settings and acceptance tests from edits by the agent they check; and list the personal settings (auto mode, sandbox, broad allow rules) the user should change. Claude Code only. Use when setting up a repo for agents, when the user asks what Claude should never do here, or for deny rules or permissions. Never writes personal settings."
allowed-tools: Bash(python3 ${CLAUDE_PLUGIN_ROOT}/shared/scripts/*), Bash(git status *), Bash(git ls-files *), Bash(jq *)
---

# Guardrails

## Current state (generated now)

Settings files: !`ls .claude/settings.json .claude/settings.local.json 2>/dev/null || echo none`
Repository settings: !`jq -c '{deny: .permissions.deny, ask: .permissions.ask, allow: .permissions.allow, sandbox: .sandbox, hooks: ((.hooks // {}) | keys)}' .claude/settings.json 2>/dev/null`
Personal project settings (keys only): !`jq -c 'keys' .claude/settings.local.json 2>/dev/null`
Ignored files (names only): !`git ls-files --others --ignored --exclude-standard --directory 2>/dev/null | head -40`
Checks to protect: !`ls -d scripts/check.sh tests/acceptance .claude/hooks .claude/skills/verify 2>/dev/null || echo none`
Release-like scripts: !`jq -c '.scripts // {} | with_entries(select(.key | test("publish|release|deploy|destroy|drop|reset|delete|prune")))' package.json 2>/dev/null; grep -nE '^(publish|release|deploy|destroy|drop|reset|delete)[A-Za-z0-9_-]*:' Makefile justfile 2>/dev/null`

Owns the `permissions` of the repository's `.claude/settings.json`. Skeleton
and limits: [templates](../../shared/templates.md). Claude Code only: when
Codex is the only target, write nothing and say so in the report.

When run standalone: read the existing settings and instructions first, know
the gate (quality-gate), and state the rules you propose, each with what it
matches here, before editing.

- **The test for every rule.** If Claude gets this wrong once, can it be taken
  back? Wrong code can be reverted; discarded uncommitted work, a leaked key, a
  merged pull request, a published package or a deployment can't. Deny only
  the second kind. Auto mode's classifier and review handle the rest, and each
  extra rule is one more thing the agent has to work around.
- **Secret files.** From the ignored-files listing, by name only (never open
  them, and never `.env` or `~/.claude.json` to see what is inside): deny
  `Read` for env files, keys, certificates, credentials and data dumps found
  here. A file only at the root is `Read(/<name>)`; a name that also exists
  below the root is `Read(<name>)`; each variant (`.env.production`) gets its
  own line.
- **Commands.** The git and gh lines from the template, plus this repository's
  own publish, release, deploy, destroy and data-delete commands as they are
  actually run (`npm run deploy`, `make release`, `cargo publish`, a script
  path). Only commands that exist here. Don't deny what the team's workflow
  needs an agent to run; ask when unsure.
- **Checks protect themselves.** For those that exist: `Edit` deny on the check
  script, `.claude/hooks/**`, `.claude/settings*.json` and the acceptance tests,
  so the agent being checked can't change what checks it. Tell the user that
  from then on edits to those files are theirs, a later setup run included:
  an agent writes a new acceptance test beside the other tests for review, and
  the user moves it into the protected folder.
- **Write last, in one edit.** After the other parts, merge into
  `.claude/settings.json`: keep every existing key and rule, append the new
  deny rules in a single edit, and keep the file valid JSON. Never add or loosen
  sandbox settings in the repository file. If it already turns the sandbox off
  or loosens it (`"enabled": false`, `allowUnsandboxedCommands: true`, a test
  runner or `docker *` in `excludedCommands`), report it: a cloned
  repository's settings can switch off a user's sandbox.
- **One sentence in the instructions.** Add the deny-rule sentence to the
  Boundaries of `AGENTS.md` (template), because cloud sessions and Projects
  threads that don't load this file still read `AGENTS.md`.
- **Personal settings.** Never write `~/.claude/settings.json`,
  `.claude/settings.local.json` or anything outside the repository, and never
  install anything. List what applies from the template's "Report: settings
  only the user can change": broad allow rules to remove, `permissions.ask` for
  pushes, `autoMode` with `"$defaults"`, home-folder key rules, the sandbox,
  the cloud environment.

## Validate

```sh
jq empty .claude/settings.json
```

Then list each deny rule with the file or command it matches in this
repository, and the limits from the template (Bash rules match command text
only; a Read rule doesn't stop `grep -r` or a script; rules load from the
folder Claude Code starts in). `/permissions` in a new session shows them. On a
repeat run, add only missing rules; with all present, report no changes.
