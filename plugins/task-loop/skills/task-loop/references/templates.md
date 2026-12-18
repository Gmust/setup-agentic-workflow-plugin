# Templates for `.task-loop/<id>/`

Keep files short and factual. Update `state.md` at the end of every phase. `timings.log` is append-only, one line per event: `<label> start|end <unix seconds>`.

## state.md

```markdown
id: pr-123-20261130
source: GitHub PR #123 <url>
branch: feature/login-validation
base: <sha at start>
checks: npm run check
dual_review: dual-review | dual-review:dual-review | code-review
code_review: code-review | review | none
acceptance: acceptance.md (3 tests) | none (<why: docs only, no observable behaviour>)
risky_paths: src/auth/ (AGENTS.md human review), .github/workflows/ (CODEOWNERS) | none
depth: standard (recommended: standard, because <reason>; chosen by: user | --depth flag | recommendation, unattended)
models: sonnet,sonnet | default | <a,b from --models>
worktree: none | .claude/worktrees/task-loop-<id> (branch task-loop/<id>)
max_rounds: 3
phase: intake | plan | acceptance | implement | review-1 | manual | review-2 | review-3 | final | done | aborted
rounds: 1:dual-review/standard VERIFIED(3) 2:code-review/medium FIXED(1) 3:dual-review/quick CLEAN
manual: none | pending | passed | problem-fixed | skipped
open_questions: Q1 (review-1), Q2 (review-2)
```

## task.md

```markdown
# <title>

Source: <PR/issue/Jira URL, or "user request">
Fetched: <date>

## Requirements
- R1: <requirement in plain words> (source: <quote or thread URL>, at path:line)
- R2: …

## Answer needed (questions from reviewers, no change requested)
- A1: <question> (thread URL)

## Acceptance criteria
- <observable result that shows the task is done>

## Already addressed / out of scope
- <outdated thread already fixed, or what this task deliberately does not cover>

## Source text
<verbatim issue body or PR thread text, trimmed of noise>
```

## plan.md

```markdown
# Plan

## Approach
<2–5 sentences>

## Steps
1. <step>, covering R1 (files: …)
2. …

## Acceptance tests
- <path>: proves R1 (<end-to-end | property | differential | unit>), or "none: <why>"

## Other tests
- <test to add or update, and what it proves>

## Checks
`<command(s)>`

## Risks
- <what could break, and how we'd notice>
- risky here: <every path AGENTS.md, CODEOWNERS or REVIEW.md marks as risky>, or "no risky paths marked"

## Manual verification
- <step → expected result>, or "none"

## Open questions
- <question>, or "none"
```

## acceptance.md

Written before any code, then frozen. Only the orchestrator writes it, and only after the user agrees to change a test.

```markdown
# Acceptance tests

They define done. The implementation makes them pass without editing them; a change needs the user's OK.

- <git hash-object output> tests/acceptance/signup_email.test.ts: R1, rejects an address without "@" (end-to-end; before the code: fails, form accepts it)
- <hash> tests/report_diff.test.ts: R2, new report matches the old for the fixture set (differential; before the code: passes)
```

## impl.md

```markdown
# Implementation notes

## Per requirement
- R1: <what changed, where>

## Deviations from plan
- <what and why>, or "none"

## Checks
- `<command>` → pass | fail (pre-existing? why we think so)

## Not verified
- <what, and why>
```

## manual.md

```markdown
# Run it and manual checks
- <date> verify skill: <what was exercised, the failing case tried> → works | problem: <output>
- <date> device check: <skill, steps> → works | problem: <description>
- <date> asked the user: <steps> → result: works | problem: <description> → fixed in <files> | skipped
```

## summary.md

```markdown
# <title>: ready to commit | not ready

## Requirements
- R1: done | partly | not done. <where, one line>

## Acceptance tests
- unchanged and passing (3) | changed with the user's OK: <path, why> | none: <why>

## Depth
standard (chosen by the user; recommended: standard)

## Needs a human reviewer
- <risky path touched, and where it is marked: AGENTS.md / CODEOWNERS / REVIEW.md>, or "none"

## Review rounds
- Round 1 (dual-review, standard): VERIFIED, 3 fixes
- Round 2 (code-review, medium): FIXED, 1 fix
- Round 3 (dual-review, quick): CLEAN

## Checks
- `<command>` → pass

## Time
<output of the timings awk from Phase 7: one line per phase and round, then the total>

## Manual checks
- passed | skipped | not needed

## Open items
- Q1: <decision the user still has to make>
- <non-blocking findings / pre-existing issues worth a ticket>

## Files changed
- path (+added/-removed)

## Proposed commit message
<message>
```
