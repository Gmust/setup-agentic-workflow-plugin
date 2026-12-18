# Working agreement

## Mission and scope

This repository publishes three plugins. `setup-agentic-workflow`: six skills
(`setup-agentic-workflow` orchestrator, `agent-entrypoints`, `quality-gate`,
`handoff`, `guardrails`, and the user-run `recurring-bugs`), shared templates
and helpers, and hooks that keep a living
`docs/HANDOFF.yaml` in context across compaction; it prepares other
repositories for coding agents. `dual-review`: a user-invoked consensus code
review (skill plus the read-only `dual-reviewer` agent), which setup recommends
and never installs, run by the user or by task-loop; see
[its AGENTS.md](plugins/dual-review/AGENTS.md). `task-loop`: a task-to-commit
loop (orchestrator skill, review-session agent, commit-guard hook) that runs
dual-review in clean-context rounds and never commits without the user; see
[its AGENTS.md](plugins/task-loop/AGENTS.md). None of them implements product
features, and none does work in this repository.

Out of scope: adding unrelated plugins, changing anyone's installed copies, and
any change to `LICENSE` authorship.

## The four copies — read this first

The plugin exists in four places, and only one of them is editable here:

| Copy | Location | Editable |
| --- | --- | --- |
| Source | `plugins/setup-agentic-workflow/` | yes — this is the only source of truth |
| Account | uploaded ZIP on claude.ai | no — rebuild and re-upload |
| Claude Code | `~/.claude/plugins/cache/gmust-plugins/setup-agentic-workflow/` | no — reinstall from source |
| Codex | `~/.codex/plugins/cache/gmust-plugins/setup-agentic-workflow/` (plugin), or `~/.agents/skills/` and `~/.agents/shared/` (copied) | no — reinstall or copy from source |

`dual-review` and `task-loop` are not part of these copies. Their sources are
`plugins/dual-review/` and `plugins/task-loop/`; each installs as a plugin or by
its `install.sh` / `install.ps1` from a zip of its folder; Codex has no equivalent.

Editing an installed copy changes nothing here and is silently lost on the next
install. Always edit the source, then rebuild the ZIP as `README.md` describes.
Never write to a path outside this repository as part of a change here.

## Source of truth, in order

1. The `SKILL.md` files under [`skills/`](plugins/setup-agentic-workflow/skills/setup-agentic-workflow/SKILL.md)
   — behavior. Each frontmatter `description` decides when that skill
   activates. The orchestrator links the parts by relative path; keep those
   links valid.
2. [`shared/evaluation.md`](plugins/setup-agentic-workflow/shared/evaluation.md)
   — the behavioral scenarios a change must still satisfy.
3. [`hooks/test.sh`](plugins/setup-agentic-workflow/hooks/test.sh) and
   [`shared/tests/test_helpers.py`](plugins/setup-agentic-workflow/shared/tests/test_helpers.py)
   — mechanical contract of the hooks and the two helpers.
4. [`README.md`](README.md) — installation and distribution.

## Code and document map

| Area | Path | Owns | Checks |
| --- | --- | --- | --- |
| Orchestrator | `.../skills/setup-agentic-workflow/SKILL.md` | Inspect once, ask once, run the parts, validate | behavioral scenarios, run by hand |
| Part skills | `.../skills/{agent-entrypoints,quality-gate,handoff,guardrails}/SKILL.md` | One artifact each; standalone and idempotent; guardrails writes last and only `.claude/settings.json` permissions | behavioral scenarios, run by hand |
| Review mining | `.../skills/recurring-bugs/SKILL.md` | Read-only proposals from merged PRs' review comments and reverts | behavioral scenarios, run by hand |
| Review plugin | [plugins/dual-review](plugins/dual-review/AGENTS.md) | Coordinator and read-only reviewer: consensus rounds, risk-based depth, optional fix and verify | its `evaluation.md`, run by hand |
| Task-loop plugin | [plugins/task-loop](plugins/task-loop/AGENTS.md) | Plan, implement, depth-based review rounds, ask before commit; commit guard | `tests/guard-git.test.sh`; its `evaluation.md`, run by hand |
| Hooks | `.../hooks/hooks.json` (read by Claude Code and Codex), `.../hooks/*.sh` | Re-inject handoff on SessionStart; remind every N mutating calls; block Stop once per turn while files changed this session are newer than the handoff, or it fails lint | `hooks/test.sh` |
| Templates | `.../shared/templates.md` | Skeletons the skills fill in, incl. `HANDOFF.yaml` and the living-handoff rule | none automated |
| Scenarios | `.../shared/evaluation.md` | How a change is judged | run by hand in disposable repositories |
| Inventory helper | `.../shared/scripts/inspect_repo.py` | Read-only repository inventory | `shared/tests/test_helpers.py` |
| Validator helper | `.../shared/scripts/validate_setup.py` | Read-only entry-point and link checks | `shared/tests/test_helpers.py` |
| Manifests | `.claude-plugin/marketplace.json`, `plugins/*/.claude-plugin/plugin.json` | Marketplace and plugin identity | none automated |
| CI | `.github/workflows/tests.yml` | The gate on three platforms | itself |

Three plugins are declared in `marketplace.json`. `dual-review` and `task-loop`
each have their own `AGENTS.md` with what differs; this file covers the repository and the setup
plugin, so a per-plugin file for setup would only restate it.

## Working rules

- Inspect before editing; preserve unrelated and untracked work.
- Confirm before any destructive action.
- State the expected evidence before implementing.
- A CLI flag or behavior seen on only some versions is documented with the
  version it needs, next to the flag; an older CLI may reject it.
- A helper must stay read-only: it may not execute a command it discovers, read
  file contents it was not asked for, or follow a reference outside the target
  repository. A change that weakens this is a defect regardless of test results.
- Both helpers use the standard library only. Do not add a dependency.
- Hooks are POSIX `sh` + `jq` + `git`, no-op without the handoff file, and
  never author handoff content — the agent writes it, hooks only inject,
  remind and gate.
- Setup never writes personal settings (`~/.claude/settings.json`,
  `.claude/settings.local.json`) or the sandbox; it lists them in the report.
  Guidance taken from Anthropic's December 2026 best-practices post names the
  command or setting, and the report tells the user to check it against their
  Claude Code version.
- Behavior claimed in any `SKILL.md` needs a scenario in `shared/evaluation.md`.
  A passing unit test is not evidence that the skill behaves correctly.

## Checks

```sh
python3 -B -m unittest discover -s plugins/setup-agentic-workflow/shared/tests -v && sh plugins/setup-agentic-workflow/hooks/test.sh && sh plugins/task-loop/tests/guard-git.test.sh
```

Standard library only; no installation step. CI runs this on Ubuntu, macOS and
Windows against Python 3.10 and 3.13, plus a `compileall` pass.

Not covered by any automated check: whether the skill actually activates from a
natural request, whether Codex loads it, and every scenario in
`shared/evaluation.md`, `plugins/dual-review/evaluation.md` and
`plugins/task-loop/evaluation.md`. Those are
exercised by hand in disposable repositories — headless `claude -p` with only
these plugins via `--plugin-dir` and `--setting-sources project,local`, and
`codex exec --trust --sandbox workspace-write` with a throwaway
`HOME`/`CODEX_HOME` and the skills plus `shared/` in the fixture's
`.agents/` — and the result belongs in the handoff. `--trust` needs codex-cli
0.169.0 or later. Older versions reject it; for them, add the entry it writes to
`$CODEX_HOME/config.toml` by hand (untested on 0.160.0). The key is the
fixture's absolute path with symlinks resolved, `/private/tmp/...` on macOS:

```toml
[projects."/private/tmp/fixture"]
trust_level = "trusted"
```

Prove what Codex loaded with a second `codex exec "List the instruction sources
you loaded."` in the fixture, and confirm it in the newest
`$CODEX_HOME/sessions/**/rollout-*.jsonl`, which holds an `# AGENTS.md
instructions` message when the file was loaded. On codex-cli 0.171.0
`--ask-for-approval` exists only on interactive `codex`, and `-c log_dir=`
writes no text log under `exec`.

## Handoff

`docs/HANDOFF.yaml` is the state that survives a context reset. Update it
after every verified step and before any long or risky one: snapshot, not log;
refs not content; under 40 lines; `next` always set. History is in git.
