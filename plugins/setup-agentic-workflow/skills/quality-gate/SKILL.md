---
name: quality-gate
description: "Establish one shared check command for a repository and, on request, CI that calls it on every pull request, a Stop hook that runs it before a cloud session may finish, and a verify skill that says how to run the app and check a change: reuse an existing script or task runner, never narrow it, compose a minimal command only when none exists, run baseline before and after. Use when a repo has no single check command, when checks and CI disagree, when adding CI or a check hook for agents, or when agents need to know how to run and check the app. Does not create AGENTS.md, deny rules or the handoff."
allowed-tools: Bash(python3 ${CLAUDE_PLUGIN_ROOT}/shared/scripts/*), Bash(git status *), Bash(git log *), Bash(git diff *), Bash(jq *)
---

# Quality gate

## Current state (generated now)

Manifests: !`ls package.json pnpm-lock.yaml yarn.lock Cargo.toml go.mod pyproject.toml Makefile justfile Taskfile.yml build.gradle pom.xml 2>/dev/null || echo none`
npm scripts: !`jq -c .scripts package.json 2>/dev/null`
Make/just targets: !`grep -hE '^[a-zA-Z_-]+:' Makefile justfile 2>/dev/null | head -20`
CI: !`ls .github/workflows .gitlab-ci.yml .circleci 2>/dev/null || echo none`
CI conditions: !`grep -nE '^[[:space:]]*(if:|paths:|paths-ignore:)' .github/workflows/*.yml .github/workflows/*.yaml 2>/dev/null | head -20`
Claude settings and skills: !`ls .claude/settings.json .claude/hooks .claude/skills/verify/SKILL.md 2>/dev/null || echo none`

Owns the single check command, CI, the check hook and the verify skill. When
run standalone: inspect manifests, scripts and existing CI first, run the
existing checks when feasible and record pass / fail / not-run with a reason as
the baseline, then propose before editing.

- **Quality gate:** Reuse an existing command. When a suitable command already
  exists, document it and leave the manifest alone: an incomplete existing gate
  is something to report and propose a change for, not something to fix as part
  of setup. Never narrow an existing script — hooks, CI steps and pull request
  templates call these by name, and removing a step from one silently weakens
  every caller. Widening what a script or a hook runs changes the contributor's
  workflow and needs explicit agreement first. Prefer the repository's own task
  runner — an `npm`/`pnpm` script, `cargo`, `go`, `make`, `just`, `task` — so a
  single documented command works on every developer platform. Compose a small
  shared command only when none exists, using the repository's runtime and
  platform conventions. When no runner exists and the only cross-platform
  option is a tool the repository does not already use, ask before adding it
  and record it in the handoff as a requirement this setup introduced, rather
  than presenting the result as dependency-free. Do not commit an OS-specific
  shell script unless the repository already standardizes on one, and never
  commit two scripts that must be kept in step. It must terminate, propagate
  any failed step as a nonzero exit, and use check-only formatting/linting
  rather than auto-fixing source.
  Avoid watch/dev servers, masked failures, deployments, or dependency
  installation as checks. Keep required tools and reproducible installation
  instructions discoverable. In a monorepo, keep each project's checks runnable
  on their own and give the root one command that runs the in-scope projects.
  When the user runs Claude in cloud sessions, the gate must pass from a fresh
  Ubuntu clone with nothing running: nothing is started for it there. Starting
  a local service the tests need (a database) belongs in the gate, guarded so
  it reuses one that already runs; installing tools belongs in the cloud
  environment's setup script, which the report proposes. Both widen the gate,
  so agree them first.
- **CI and contributing:** When requested, reuse the existing CI provider and
  make CI call the same quality gate on every pull request, with slow checks
  that stay out of the local gate added there. Give the job that runs the gate
  a stable name, so branch rules can require it, and no `if:` condition or path
  filter: a required job that is skipped counts as passed. Preserve existing
  triggers and permissions; an existing gate job behind a condition is reported
  with a proposed change, not edited silently. When the repository claims
  multiple platforms, run CI on those platforms rather than asserting support.
  Add contributor instructions only when they add missing information.
- **Check hook (Claude Code, only when the user runs cloud sessions and asks
  for it):** `.claude/hooks/check-on-stop.sh` from the
  [template](../../shared/templates.md), with the gate filled in, registered as
  a Stop hook in `.claude/settings.json` next to any existing one. In a cloud
  session it runs the gate when Claude tries to stop and sends failures back
  (exit 2); after three failed tries it lets the session end with a message,
  so a broken check can't loop forever. Locally it does nothing. It is a `sh`
  script even where the repository has no shell scripts, because cloud
  sessions run on Ubuntu. Guardrails then protects the hook, the settings and
  the gate from edits by the agent.
- **Verify skill (only for an app an agent can run, on request):**
  `.claude/skills/verify/SKILL.md` from the template: exact commands to
  install, start the services it needs, load test data and start the app
  without a screen; then, for a change, exercise the changed part, try
  something that should fail, and show the output. Test data only. Follow it
  yourself in a fresh clone and fix each broken step before reporting it done;
  report the slow or flaky parts. Link it from the `Checks` section so Codex
  can follow it too.

Document the command in the `Checks` section of `AGENTS.md` if that file exists
(see [templates](../../shared/templates.md)); otherwise report where it should go.
List an existing local run/dev command there too, labelled as not part of the gate,
and say what done means: the gate passes, and for a runtime change the verify
skill was followed, when there is one.

## Validate

Inspect selected commands before executing them. After changes, run the gate
and compare against the baseline; identify pre-existing failures separately and
never weaken checks or fix unrelated product code to make setup pass. Use bounded
execution for commands that could hang. Compilation alone does not establish
native platform support. Report the command, baseline delta, platforms actually
observed, and what the gate does not cover.

Test a check hook in a fresh temporary clone, never in the working tree: run it
with `CLAUDE_CODE_REMOTE=true` and `CLAUDE_PROJECT_DIR` set to the clone. It
must exit 0 while the gate passes, and 2 with the failure on stderr after you
break a test on purpose there; run it three more times to see it give up with
exit 0. Then delete the clone and the `check-on-stop.*` files it left in the
temporary folder. Use fake secrets only, and nothing that publishes, pushes or
deploys.
