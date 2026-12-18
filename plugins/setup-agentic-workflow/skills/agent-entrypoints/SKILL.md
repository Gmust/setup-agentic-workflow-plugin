---
name: agent-entrypoints
description: "Add, standardize or trim agent instruction files: root AGENTS.md and CLAUDE.md with @AGENTS.md import, per-project AGENTS.md in monorepos (plus a CLAUDE.md importing it for Claude), the working agreement, boundaries (do-not-touch paths, human-review paths, shared contracts), a map of only what the code doesn't show (requirements, ADRs, an existing spec framework such as OpenSpec, the design source of truth, services reached indirectly), an optional ROADMAP.md holding only the milestones the user names, and review entry points (REVIEW.md, PR template, CODEOWNERS) when the team uses AI review. Every rule carries its reason; folder tours, capitalized MUSTs and rules a tool enforces are proposed for removal. Use when a repo needs AGENTS.md, CLAUDE.md or REVIEW.md created, merged, de-duplicated or trimmed, or when the map is missing or stale. Does not touch checks, CI, settings or the handoff."
allowed-tools: Bash(python3 ${CLAUDE_PLUGIN_ROOT}/shared/scripts/*), Bash(git status *), Bash(git log *), Bash(git diff *)
---

# Agent entry points

## Current state (generated now)

Files: !`ls AGENTS.md CLAUDE.md .claude/CLAUDE.md REVIEW.md .github/pull_request_template.md .github/CODEOWNERS CODEOWNERS 2>/dev/null || echo none`
Root AGENTS.md head: !`head -40 AGENTS.md 2>/dev/null`
Root CLAUDE.md head: !`head -20 CLAUDE.md .claude/CLAUDE.md 2>/dev/null`
Roadmap and specs: !`ls -d ROADMAP.md docs/ROADMAP.md openspec 2>/dev/null | grep . || echo none`
Monorepo markers: !`ls pnpm-workspace.yaml go.work turbo.json nx.json MODULE.bazel settings.gradle 2>/dev/null; jq -c .workspaces package.json 2>/dev/null; grep -l '^\[workspace\]' Cargo.toml 2>/dev/null`

Owns `AGENTS.md`, `CLAUDE.md`, per-project instructions, the working agreement
and the map. Skeletons, and the rules every instruction line must meet, are in
[templates](../../shared/templates.md). Fill them from the repository, drop
sections that do not apply, and prefer an existing file's headings over
imposing new ones.

When run standalone: read existing instructions and the worktree first, establish
the repository shape (single project, monorepo, or a folder of separate repos —
see [setup-agentic-workflow](../setup-agentic-workflow/SKILL.md)), and state gaps
and proposed edits before writing. Never delete files, discard user changes, or
replace existing instructions wholesale; merge, and ask only when a conflict
requires removing a user rule. Ask for the intended agents (Codex, Claude, both),
for a UI product the design source of truth if not inferable, and, when no
roadmap exists, whether agents get one.

- **Agent entry points:** Codex uses root `AGENTS.md`; Claude uses root
  `CLAUDE.md` or existing `.claude/CLAUDE.md`. For both agents, prefer shared
  rules in `AGENTS.md` and a root `CLAUDE.md` importing `@AGENTS.md`. For an
  existing `.claude/CLAUDE.md`, the relative import is `@../AGENTS.md`. Preserve
  Claude-specific rules. Avoid import cycles. An existing file for one agent
  does not automatically satisfy the other. Preserve working arrangements rather
  than moving rules just to match this preferred shape. When an existing
  `CLAUDE.md` and `AGENTS.md` already repeat most of one another, say so with
  the share that overlaps and offer to replace the duplicated half with an
  import; make that change only if the user accepts it, never silently.
- **Per-project instructions:** In a monorepo, keep shared rules in the root
  `AGENTS.md` and give each in-scope project its own `AGENTS.md` holding only
  what differs: purpose, ownership boundary, check commands, and local
  constraints. Do not restate or copy root rules into it; two copies drift.
  When Claude is a target, give each such project a `CLAUDE.md` containing
  `@AGENTS.md`, its own file: Claude loads a subdirectory's `CLAUDE.md` on
  demand and the root one by walking up from where it starts, so never import
  the root `AGENTS.md` there — that loads root rules twice and still misses
  the project's deltas. A single-project
  repository gets root files only. In the root map, reference each in-scope
  package's `AGENTS.md` as a relative Markdown link rather than as plain text,
  so a renamed or moved package breaks the link instead of leaving the map
  quietly wrong, and so the validator resolves those files from the root.
- **Lean instructions:** Write only what an agent can't learn from the code,
  give each rule its reason, and use plain sentences (the full list is at the
  top of [templates](../../shared/templates.md)). A rule that must never break
  also gets a mechanism, a deny rule (guardrails) or a hook or CI step
  (quality-gate), and keeps one sentence here. In existing `AGENTS.md`,
  `CLAUDE.md` and `REVIEW.md`, list what fails those rules as proposed
  removals with `path:line` and the reason: folder or structure tours,
  IMPORTANT or MUST in capitals, "think hard" or "be thorough", step-by-step
  procedures (offer to move a real one into a skill), rules a linter, formatter
  or hook already enforces, and fixes for an old model's mistakes. Remove only
  what the user accepts; they are the user's rules. Recommend `/context` to see
  what the files cost and `/doctor prompt-audit` after each model change.
- **Working agreement:** Keep instructions concise: source-of-truth order,
  inspect-before-editing, preserving unrelated work, destructive-action
  confirmation, expected evidence before implementation, focused changes,
  verification, handoff, and turning a bug review missed into a rule or a
  check. Link to detail rather than duplicating it.
- **Boundaries:** List the paths agents must not edit without asking:
  secrets and env files, generated output, lockfiles, vendored code,
  migrations, CI workflows, infra/deploy and production config, and the
  paths that always need a human reviewer (auth, billing, CI and release
  workflows, installers or updaters). Name only paths that exist
  in this repository; never ship a generic list. When several projects share a
  contract (OpenAPI, proto, GraphQL schema, shared types package), list it with
  its owning project and its consumers: changing it needs confirmation and
  names every consumer it affects.
- **Map:** Only what the code doesn't show an agent: where requirements,
  architecture and accepted decisions live; services or jobs the code reaches
  only indirectly (by URL, queue name or another repository); areas whose
  check differs from the root gate. No row per folder and no description of
  what directories contain: agents read the tree, and such a description goes
  stale. Link documents only when they exist. Label plans and unresolved decisions.
  Add a short missing section only when useful; do not fabricate a full spec,
  architecture, or precedence between conflicting documents.
  A spec framework already in use owns its content. With OpenSpec, link
  `openspec/config.yaml` context (or the older `openspec/project.md`) for stack
  and conventions, `openspec/specs/` as current behavior and
  `openspec/changes/` as plans; never restate that stack or those conventions
  in `AGENTS.md`, since two copies drift.
  For a UI product, link the design source of truth (Figma URL, `DESIGN.md`,
  tokens, Storybook) in the source-of-truth order and the map, stating whether
  code or design wins on conflict; in a monorepo, one per UI project when they
  differ (web, mobile, desktop and admin apps often do). Do not generate
  tokens or specs.
- **Roadmap:** Only when the user wants one; ask when none exists. Root
  `ROADMAP.md` holds the milestones the user names, in their order, each with
  an observable done-when, plus what is not planned. Never invent, split,
  reorder or estimate milestones. Without them, create no file and no roadmap
  entry in `AGENTS.md`; say so in the report. Link it in the
  source-of-truth order as a plan below specs and code, and link each
  milestone to its spec (an OpenSpec change, an issue) when one exists. An
  existing roadmap is linked, not rewritten.
- **Review entry points:** Only when the team uses AI review (Claude Code's
  Code Review, `/dual-review`); ask if not inferable. Root `REVIEW.md` from
  facts already gathered: what Important means from the mission and
  constraints, Do not report from the check command and the generated,
  vendored and lockfile paths, Always check from the Human review required
  paths and rules no linter can enforce. Keep it short and specific to this
  repository; never paste a stack's generic best practices. Cap Nits at five
  and require `path:line` evidence: uncapped nits turn into extra fix rounds.
  Add a "when <area> changes, check <what broke there last time>" line only
  from an incident, revert or review the user or the history names. On a
  GitHub repository without a pull request template, add one with Testing,
  Risk and How to revert. `CODEOWNERS` only with handles the user gives,
  covering `.github/`, `.claude/`, the check script, acceptance tests and
  dependency manifests as well as the Human review required paths (template);
  recommend the branch rules that make it count, never apply them.

Keep credentials, private prompts and machine-specific absolute paths out.

## Validate

```sh
python3 ${CLAUDE_PLUGIN_ROOT}/shared/scripts/validate_setup.py <repo-root> --agents codex claude
```

Use `--claude-file .claude/CLAUDE.md` for that location; in a monorepo run once
per project that received its own instructions. It checks required files, inline
local links and standalone `@file` imports (cycles, depth); it does not parse
Markdown fully or prove agent activation. On a repeat run fill only remaining
gaps: no duplicate sections or imports. Report no changes if already met.
