# Setup Agentic Workflow

[![tests](https://github.com/Gmust/setup-agentic-workflow-plugin/actions/workflows/tests.yml/badge.svg)](https://github.com/Gmust/setup-agentic-workflow-plugin/actions/workflows/tests.yml)
![agents](https://img.shields.io/badge/agents-Claude_Code%20%7C%20Codex-8A63D2)
![python](https://img.shields.io/badge/python-3.10%2B-3776AB)
![dependencies](https://img.shields.io/badge/dependencies-none-2ea44f)
![license](https://img.shields.io/badge/license-MIT-lightgrey)

A plugin that prepares a repository for coding agents — scoped instructions,
one trustworthy check command, a living handoff, optional CI — and then keeps
that handoff in the agent's context across long sessions. Six skills plus
three hooks. Single-project repositories and monorepos. The same marketplace
has [`dual-review`](plugins/dual-review/README.md), a separate two-reviewer
consensus code review that setup recommends but never installs, and
[`task-loop`](plugins/task-loop/README.md), which takes a task to reviewed,
ready-to-commit code on top of dual-review.

It sets up the workflow. It does not implement product features, scaffold a
stack you have not chosen, or weaken your existing checks to make setup pass.

It follows the shift in Anthropic's [*Rethinking Claude Code best
practices*](https://claude.dev/blog/rethinking-claude-code-best-practices/)
(December 2026): what a person used to do in the prompt, the setup does now.
Short instructions hold only what the code can't show, deny rules stop what
can't be undone, the checks are out of the agent's reach, and a fresh session
reviews instead of the author.

<img src="docs/assets/cat-walk.gif" width="96" alt="">

## What it creates

| Artifact | Where | Purpose |
| --- | --- | --- |
| Agent entry points | `AGENTS.md`, `CLAUDE.md` (or `.claude/CLAUDE.md`) | Shared rules once, imported rather than duplicated |
| Per-project instructions | `<project>/AGENTS.md`, plus `<project>/CLAUDE.md` holding `@AGENTS.md` for Claude | In a monorepo, only what differs from the root |
| Map | inside `AGENTS.md` | Only what the code doesn't show: where requirements, decisions and the design source live, services reached only indirectly, areas with their own check. No folder tour. A spec framework already in use (OpenSpec) is linked, never copied |
| Roadmap | `ROADMAP.md` | Only when you want one (setup asks): the milestones you name, in your order, each with a done-when, plus what is not planned. Agents work toward the current one and change only its status |
| Boundaries | inside `AGENTS.md` | Real paths not to edit without asking — secrets, generated output, lockfiles, migrations, CI workflows, infra — paths that always need a human reviewer, and shared contracts with their owner and consumers |
| Review instructions | `REVIEW.md`, `.github/pull_request_template.md`, `CODEOWNERS` | Only when the team uses AI review (Claude Code's Code Review or `/dual-review`): what counts as Important here, what not to report, what to always check, at most five nits — from this repository's facts, never a generic checklist. The PR template asks for Testing, Risk and How to revert. `CODEOWNERS` only with handles you give, over `.github/`, `.claude/`, the checks and the risky paths |
| Deny rules | `.claude/settings.json` | Claude Code: reading ignored secret files, discarding uncommitted work, merging PRs, and your own publish and deploy commands are denied; the check script, hooks, settings and acceptance tests can't be edited by the agent they check. Written last, merged, never touching personal settings |
| Check hook | `.claude/hooks/check-on-stop.sh` | On request, for cloud sessions: runs the gate before Claude may stop and sends failures back; gives up after three tries |
| Verify skill | `.claude/skills/verify/SKILL.md` | On request, for an app an agent can start: how to run it from a fresh clone without a screen, with test data, and check a change |
| Handoff | `docs/HANDOFF.yaml` | Living snapshot: goal, done, wip, blocked, next, decisions — ~40 lines, refs not content |
| Quality gate | your repository's own runner | One command that terminates and fails loudly |
| CI | your existing provider | Calls the same command, on the platforms you claim to support |

Existing files are merged, never replaced wholesale. A second run on an
already-configured repository makes no changes.

## Skills

| Skill | Does | Standalone trigger |
| --- | --- | --- |
| `setup-agentic-workflow` | Inspects once, asks once, runs the four parts in order, validates, and lists the settings only you can change | "prepare this repo for agents" |
| `agent-entrypoints` | `AGENTS.md`, `CLAUDE.md` (+`@AGENTS.md`), monorepo per-project files, boundaries, a map of what the code doesn't show; `ROADMAP.md` on request; `REVIEW.md`, PR template and `CODEOWNERS` when AI review is used. Proposes removing folder tours, capitalized MUSTs and rules a tool enforces from existing files | "add AGENTS.md", "trim CLAUDE.md", "add REVIEW.md" |
| `quality-gate` | One check command; CI on it for every PR, unconditionally; on request a cloud check hook and a verify skill. Never narrows an existing script | "set up checks", "add CI for agents", "add a verify skill" |
| `handoff` | `/handoff [note]` refreshes `docs/HANDOFF.yaml`; first run adds the rule and optional hooks | "save progress", "snapshot state" |
| `guardrails` | Deny rules in `.claude/settings.json` for what can't be undone, edit protection for the checks, and a list of personal settings to change (auto mode, sandbox, allow rules). Claude Code only | "what should Claude never do here", "add deny rules" |
| `recurring-bugs` | `/recurring-bugs [n]`: reads review comments and reverts on the last 50 merged PRs with `gh` and proposes a test, lint rule or `REVIEW.md` line for each problem seen twice. Changes nothing | "what keeps slipping through review" |

Each skill injects the repository's current state when it loads (`!`cmd``), so
inspection costs no tool calls, and pre-approves its bundled scripts.

## Code review

A separate plugin, [`dual-review`](plugins/dual-review/README.md) — install it
only if you want it. You run `/dual-review` yourself, or task-loop runs it in its review rounds; Claude Code only: two
read-only reviewers review the change in parallel, each round in a fresh
session, and re-review one numbered fix list until both agree. Depth follows
the change's risk; risky changes add a security reviewer. Findings carry every
instance of a bug class, pre-existing bugs are listed apart, and a root
`REVIEW.md` overrides the defaults. `--fix` applies the agreed fixes and has
fresh reviewers verify them. Nothing is committed. Also ships as a zip with
`install.sh` / `install.ps1` for use without the plugin system.

## Task loop

A separate plugin, [`task-loop`](plugins/task-loop/README.md), that needs
`dual-review` and installs it with itself. Give `/task-loop` PR review comments,
an issue or a plain-text task: it plans and implements, then runs review rounds,
each in a fresh session (dual-review with `--fix`, then `/code-review`), at a
depth you pick — quick, standard or deep, never below deep on the paths your
repository marks as risky. It writes the acceptance tests before the code and
keeps them frozen, runs the project's verify skill before asking you for manual
checks, times every phase, can work in its own git worktree, and stops with the
code ready to commit. It never commits,
pushes or posts on its own; a hook blocks that while a run is active. Claude
Code only.

## Context persistence

Long sessions lose context on compaction; `docs/HANDOFF.yaml` is what survives.
Three hooks in the plugin's `hooks/hooks.json`, read by Claude Code and by Codex
(see [Codex — plugin](#codex--plugin) for trusting them there), all no-op unless
that file exists:

| Hook | When | Does |
| --- | --- | --- |
| `handoff-inject.sh` | SessionStart (startup, resume, compact, clear) | Puts the handoff plus `git log -5` / `git status --short` back into context; flags lint problems |
| `handoff-counter.sh` | PostToolUse | Every `HANDOFF_EVERY` (default 15) mutating calls — Edit/Write, Codex `apply_patch`, or Bash that looks like a write — reminds the agent to refresh, with current git facts; resets whenever the handoff's content changes |
| `handoff-stop.sh` | Stop | Refuses to end the turn while files changed this session are newer than the handoff, or `next` is empty, or the file exceeds 40 lines. Once per turn |

`HANDOFF_FILE` overrides the path, relative to the session's directory or, when
it is not there, the git root. Remove the Stop entry from
the installed copy of `hooks/hooks.json` if the gate is too strict for your
workflow; a reinstall restores it, and Codex treats the edited file as a changed
hook that must be trusted again. Without the
plugin, `@docs/HANDOFF.yaml` in `CLAUDE.md` loads the snapshot at session start
(re-read after compaction not guaranteed); Codex gets the rule in `AGENTS.md`
only.

Headless `claude -p` runs get the same gate (observed on 2.1.329): a blocked
stop buys one more turn, then the run ends whether or not that turn updated the
handoff.

Known gap: nothing fires right before compaction — a PreCompact hook cannot make
the model write. The counter bounds staleness; lower `HANDOFF_EVERY` for very
long sessions.

## How it works

```mermaid
flowchart TD
    A["Inspect the repository<br/>manifests, checks, CI, existing instructions"] --> B{"What shape is it?"}
    B -->|"parent has no VCS,<br/>subfolders do"| C["Separate repositories:<br/>set each up on its own,<br/>nothing in the parent"]
    B -->|"workspace config<br/>declaring members"| D["Monorepo:<br/>root rules + per-package AGENTS.md<br/>holding only the differences"]
    B -->|"one manifest"| E["Single project:<br/>root files only"]
    C --> F["Ask only what the repository<br/>cannot answer for itself"]
    D --> F
    E --> F
    F --> G["Write the minimum<br/>reusing existing paths and commands"]
    G --> H["Validate entry points,<br/>links and imports"]
    H --> I["Leave docs/HANDOFF.yaml saying<br/>what was actually verified"]
    I --> J["Hooks re-inject it after compaction<br/>and block Stop once while it is stale or invalid"]
```

## Install

### Claude Code — plugin

```
/plugin marketplace add Gmust/setup-agentic-workflow-plugin
/plugin install setup-agentic-workflow@gmust-plugins
/plugin install dual-review@gmust-plugins           # optional code review
/plugin install task-loop@gmust-plugins             # optional: task → ready-to-commit (brings dual-review)
```

### Claude Code — from a checkout

```sh
git clone https://github.com/Gmust/setup-agentic-workflow-plugin
claude --plugin-dir setup-agentic-workflow-plugin/plugins/setup-agentic-workflow \
       --plugin-dir setup-agentic-workflow-plugin/plugins/dual-review \
       --plugin-dir setup-agentic-workflow-plugin/plugins/task-loop
```

Copying single skill folders into `~/.claude/skills/` is not supported any more:
the skills reference `../../shared/` and `${CLAUDE_PLUGIN_ROOT}`, and the hooks
live in the plugin's `hooks/hooks.json`.

### Codex — plugin

```sh
codex plugin marketplace add Gmust/setup-agentic-workflow-plugin
codex plugin add setup-agentic-workflow@gmust-plugins
```

Codex reads this repository's `.claude-plugin/marketplace.json`; a local
checkout path works in place of `Gmust/...`. Observed with codex-cli 0.160.0 and
0.171.0 on 2026-11-20: the plugin is copied to `$CODEX_HOME/plugins/cache/`
and a new session lists the four skills as `setup-agentic-workflow:<skill>`.
`codex plugin list` also offers `dual-review` and `task-loop`; both are Claude Code only.

Codex runs the same three hooks from the plugin's `hooks/hooks.json`, but only
once you trust them: open `/hooks` in interactive `codex` and trust the
plugin's SessionStart, PostToolUse and Stop hooks. Until then `codex exec`
skips them without a warning. Observed with codex-cli 0.171.0 on a disposable
fixture after trusting them once: a plain `codex exec` injected the handoff at
session start, counted the `apply_patch` edit and not the shell reads, and
blocked Stop once, then let it pass. After a bundled script was changed, every
hook of the plugin reported `Failed` until the script was restored. Codex's
hooks docs say a plugin update that changes a script needs a new review;
trusting again after such a change is untested here. The hook commands are
POSIX `sh`; Codex on Windows is untested and the plugin sets no
`commandWindows` override.

### Codex — copied skills

Without the plugin system:

```sh
git clone https://github.com/Gmust/setup-agentic-workflow-plugin
mkdir -p ~/.agents/skills
cd setup-agentic-workflow-plugin/plugins/setup-agentic-workflow/skills
cp -R setup-agentic-workflow agent-entrypoints quality-gate handoff guardrails recurring-bugs ~/.agents/skills/
cd -
cp -R setup-agentic-workflow-plugin/plugins/setup-agentic-workflow/shared ~/.agents/shared
```

`shared/` must sit two levels up from each `SKILL.md` so `../../shared/` links
resolve; the plugin route keeps that layout. Two skill features are Claude Code
only. Codex reads the `` !`cmd` `` state-injection lines as literal text
(codex-cli 0.171.0; setup still completed in that run). Nothing sets
`${CLAUDE_PLUGIN_ROOT}` for copied skills; Codex sets it for plugin hook
commands, and in skill bodies under the Codex plugin route it is untested.

Copied skills get no hooks. Codex gets the handoff rule from `AGENTS.md` unless
the project is marked untrusted.
Codex has been observed activating the skill on constructed fixtures with the
four skills in the target repository's own `.agents/skills/` (not
`~/.agents/skills/`, where the copy route puts them) and a request that did not
name the skill: codex-cli 0.160.0, and 0.171.0 with and without saved project
trust. A project marked untrusted still lists those skills but gets no
`AGENTS.md`. See [Feedback wanted](#feedback-wanted) for what is still open.

## Use

Ask for it in your own words — the skill activates on the request, not on its
name:

```
Prepare this repository for working with coding agents.
Add AGENTS.md and rules for agents here.
Set up checks and a handoff for agentic work.
/handoff finished the retry logic, tests green
/recurring-bugs                      # every few weeks, on a GitHub repository
/dual-review main --fix              # with the dual-review plugin
/task-loop pr 123                    # with the task-loop plugin
```

It inspects the repository first, states the gaps and the files it proposes, and
asks only the questions it cannot answer from what it found.

## What it refuses to do

This is the part that distinguishes it from "generate me an AGENTS.md":

- **It will not edit your manifest** when a suitable check command already
  exists. An incomplete gate is reported and a change proposed, not applied.
- **It will not narrow an existing script.** Hooks, CI steps and pull request
  templates call scripts by name; removing a step from one weakens every caller.
- **It will not widen a hook** without asking — making `pre-push` slower changes
  everyone's workflow.
- **It will not write "tested"** about something it did not run. Checks it could
  not execute are recorded as not run, with the reason.
- **It will not scaffold a product** for an empty repository, or invent a spec,
  an architecture, a roadmap milestone, or a precedence between conflicting
  documents.
- **It will not touch your personal setup** — no installing skills, hooks or MCP
  servers as a side effect of repository setup, and no edits to your personal
  settings (auto mode, sandbox, allow rules): it lists them in the report.
- **It will not delete your rules.** Folder tours, capitalized MUSTs and rules a
  linter already enforces are proposed for removal, with the reason, and
  removed only on your yes.
- **It changes nothing on a repeat run** when the requested setup is already
  complete, including dates and handoff text.

## Feedback wanted

Two things are thin, and one report helps either of them:

1. **Codex in daily use.** Activation has been observed only on constructed
   fixtures, with the skills in the repository's own `.agents/skills/`. Install
   through the Codex plugin route above, trust the repository (`codex exec
   --trust` needs codex-cli 0.169.0 or later; older versions reject the flag, so
   accept the trust prompt in interactive Codex), run it in a repository with
   no agent files, phrase the request in your own words, and do not name the
   skill. Did it activate? Then run `codex exec "List the instruction sources
   you loaded."` there: does it list the generated `AGENTS.md`?
2. **A real monorepo.** Several packages with genuinely different check
   commands. The monorepo branch has been exercised on a constructed fixture and
   on a two-crate workspace, not on a large one in daily use.

Useful in any report: the resulting `docs/HANDOFF.yaml` — if it claims something
was verified that never ran, that is the most serious defect this skill can
have — and whether a second run with the same answers changed anything.

Run it on a branch or on something disposable: the skill writes into the
repository. `git checkout -- . && git clean -fd` undoes everything.

## Helper scripts

Both helpers are read-only, standard-library Python, and optional — the skill
falls back to manual inspection when Python is unavailable. Neither executes any
command it discovers, and neither follows references outside the target
repository.

```sh
python3 shared/scripts/inspect_repo.py <repo-root> [--max-depth N]
python3 shared/scripts/validate_setup.py <repo-root> --agents codex claude --document docs/HANDOFF.yaml
```

`inspect_repo.py` prints a bounded inventory of manifests, entry points, checks
and CI files. It matches a fixed list of known names plus a few suffixes, so an
empty `paths` result means the ecosystem is unrecognized, not that the
repository is empty; `unclassified_root_files` surfaces the root files it could
not classify, which is where an unfamiliar stack shows up.

`validate_setup.py` exits nonzero when a required entry point is missing, a
local Markdown link points at nothing, an import escapes the repository, or
imports form a cycle. Its `verified` block reports how many documents, local
links and imports were actually checked, so a green result on a file with no
links is not mistaken for a thorough pass.

### What the validator does not do

It parses a simple Markdown subset. Fenced and indented code blocks are skipped,
so example paths are not reported. Reference-style links, complex links and
inline `@` mentions produce warnings for manual review rather than errors. It
does not validate heading anchors, prove that an agent loaded the generated
instructions, or reason about CI semantics.

## Development

```sh
python3 -B -m unittest discover -s plugins/setup-agentic-workflow/shared/tests -v
sh plugins/setup-agentic-workflow/hooks/test.sh
sh plugins/task-loop/tests/guard-git.test.sh
```

CI runs the Python suite on Ubuntu, macOS and Windows against Python 3.10 and
3.13, and the hooks self-check and task-loop's commit-guard tests on Ubuntu and
macOS.

The suite covers helper mechanics only. Behavioral scenarios for the skill
itself live in `shared/evaluation.md`; run them in disposable repositories,
twice with the same answers, and compare file bytes between runs. A passing unit
test is not evidence that the skill behaves correctly.

## Credits

The walking cat is a 32×32 sprite from a royalty-free pixel-art pack; its
palette is Zenit-241.

## License

MIT. See [LICENSE](LICENSE).
