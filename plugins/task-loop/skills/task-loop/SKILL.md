---
name: task-loop
description: Take a task from a pull request's review comments, a GitHub or Jira issue, or a plain-text request; plan it, write the acceptance tests first, implement it; run it through clean-context review rounds (/dual-review and /code-review, at a quick, standard or deep depth the user picks) that apply agreed fixes; ask the user for manual checks when they are needed; and stop with the code ready to commit, asking before any commit. Use when the user runs /task-loop.
argument-hint: "<pr 123 | PR URL | issue 45 | issue URL | JIRA-123 | \"task text\"> [--depth quick|standard|deep] [--models a,b] [--worktree] [--confirm-plan] [--max-rounds N] | resume [id] | abort [id]"
disable-model-invocation: true
allowed-tools: Bash(git status *) Bash(git diff *) Bash(git log *) Bash(git rev-parse *) Bash(git branch --show-current) Bash(git ls-files *) Bash(git hash-object *) Bash(gh pr view *) Bash(gh issue view *) Bash(gh repo view *) PowerShell(git status *) PowerShell(git diff *) PowerShell(git log *) PowerShell(git rev-parse *) PowerShell(git branch --show-current) PowerShell(git ls-files *) PowerShell(git hash-object *) PowerShell(gh pr view *) PowerShell(gh issue view *) PowerShell(gh repo view *)
hooks:
  PreToolUse:
    - matcher: "Bash|PowerShell"
      hooks:
        - type: command
          command: 'for f in "$CLAUDE_PROJECT_DIR/.claude/skills/task-loop/scripts/guard-git.sh" "$HOME/.claude/skills/task-loop/scripts/guard-git.sh"; do [ -f "$f" ] && exec sh "$f"; done; exit 0'
---

# task-loop

You are the orchestrator of this pipeline:

```
preflight → intake → plan → acceptance tests → choose depth → implement → checks
  → review rounds    (each a NEW fresh reviewer session; which reviews run depends on the depth)
  → run it           (the project's verify skill or a device check; ask the user only for the rest,
                      before the last planned round)
  → final report → ask the user whether to commit
```

### Depth

The depth decides how much review the task gets, and so how long it takes. Every round is a new `task-loop-reviewer` session.

| Depth | Round 1 | Round 2 | Round 3 and later | Default max rounds |
|---|---|---|---|---|
| `quick` | `dual-review --depth quick` | only if round 1 left unverified changes: `dual-review --depth quick` | none | 2 |
| `standard` | `dual-review --depth standard` | always: `/code-review medium` | only if the previous round left unverified changes: `dual-review --depth quick` | 3 |
| `deep` | `dual-review --depth deep` | always: `dual-review --depth deep` + `/code-review high` | only if the previous round left unverified changes: same as round 2 | 3 |

`dual-review` always runs with `--fix`, so it applies its agreed fixes and has fresh reviewers verify them. A round that changed code only that way reports `VERIFIED` and needs no follow-up round. A round whose changes nobody verified (code-review fixes, or a dual-review verify that didn't approve) reports `FIXED`, and only `FIXED` triggers the next round. If `CODE_REVIEW` is `none`, rounds that would run only `/code-review` run `dual-review --depth quick` instead.

**Models.** At `quick`, the review session runs on `sonnet` (pass `model: sonnet` on the Agent call) and dual-review gets `--models sonnet,sonnet`. At `standard` and `deep`, both use their default models, normally the session's model. `--models a,b` overrides dual-review's two reviewers at any depth.

Arguments: `$ARGUMENTS`

## Ground rules

1. **No commits without the user.** Never commit, push, merge, rebase, reset, stash, switch branches, discard changes, or post to GitHub/Jira on your own. The only commit is in Phase 7, after the user says yes. While `.task-loop/lock` exists, a hook blocks the git and gh shell commands that do these things. It doesn't see MCP tool calls (Jira, GitHub connectors): for those, this rule is the only guard.
2. **Reviews run in clean sessions.** Every review round is a new subagent of type `task-loop-reviewer` (`task-loop:task-loop-reviewer` when task-loop is installed as a plugin; use whichever your list of agent types shows). Spawn it by that type, never as a fork and never by resuming an earlier reviewer: a fork inherits this conversation, and the point is that the reviewer has not seen how the code was written.
3. **One writer at a time.** The reviewer edits the same working tree. While it runs, do not edit files; wait for its report.
4. **Don't argue the reviewer down.** You may set aside a reviewer fix only when it contradicts a requirement in `task.md`. Then ask the user.
5. **Ask instead of guessing** when something can only be checked by a person (UI, a device or emulator, an external service, secrets, accounts). Never claim it works.
6. **Persist state** in `.task-loop/<id>/` after every phase, so the run survives compaction and can be resumed.
7. **Time every phase and round**, so the user can see where the time goes. At the start and at the end of each one, append a line to `.task-loop/<id>/timings.log`:
   ```sh
   printf '%s %s %s\n' <label> start "$(date +%s)" >> .task-loop/<id>/timings.log   # and: <label> end
   ```
   Labels: `intake`, `plan`, `acceptance`, `implement`, `review-1`, `review-2`, …, `manual` (running the app, and waiting for the user), `final`.
8. Talk to the user in their language. Keep updates between phases to one or two lines.

## Phase 0: Preflight (before the lock)

1. Subcommands:
   - `resume [id]`: read `.task-loop/<id>/state.md`, or for a worktree run `.claude/worktrees/task-loop-<id>/.task-loop/<id>/state.md` (latest task of either if no id), including `depth`, `models`, `worktree`, `dual_review`, `code_review`, `acceptance` and `risky_paths`. If `phase` is `done` or `aborted`, say so and stop: start a new run instead. Otherwise go to the repo root (step 3); if `worktree` is set, enter it again with the EnterWorktree tool (`path` = that folder). Warn if `HEAD` moved since `base`. Write `.task-loop/lock` with the id again, so the commit guard is on, then continue from the next unfinished phase.
   - `abort [id]`: `rm -f .task-loop/lock`, set phase `aborted` in state.md, leave the working tree untouched, stop.
2. Flags: `--depth quick|standard|deep` (skips the depth question in Phase 2), `--models a,b` (dual-review's two reviewer models), `--worktree` (work in a separate git worktree, step 8), `--confirm-plan` (always stop after the plan), `--max-rounds N` (total review rounds; overrides the depth's default, minimum 1).
3. `git rev-parse --show-toplevel`. Not a git repo → stop. Work from the repo root.
4. If `.task-loop/lock` exists, an earlier run is active or crashed. Ask: resume it, abort it, or cancel.
5. Find the review skills in your skill list, by name and description:
   - `DUAL_REVIEW`: `dual-review`; or `dual-review:dual-review` (plugin install); or a `code-review` whose description starts "Two independent fresh-context reviewers" (dual-review installed with `--as-code-review`). If none is listed, stop. Either dual-review isn't installed, or the installed version still has `disable-model-invocation: true`, which hides it from you and blocks the call. Tell the user to update dual-review.
   - `CODE_REVIEW`: the bundled `code-review`. If dual-review has taken over `code-review`, use the bundled review's alias `review`. If neither is available, set `none` and tell the user that rounds which would run only code-review will run a quick dual-review instead.
   - `gh` must work for GitHub sources.
6. `git status --porcelain`, **before** any branch switch or worktree. If the tree is dirty, ask: include these changes in the task (they will be reviewed too) or stop so the user can handle them. Never stash on your own. With `--worktree`, uncommitted changes can't come along: say they stay in the main checkout, and ask whether to continue without them or cancel.
7. Detect the source and fetch it (see [references/intake.md](references/intake.md)). Fetch everything that needs `gh api` here: once the lock is set (step 11), the hook blocks every `gh api` call. Choose an id: `pr-<n>-<yyyymmdd>`, `issue-<n>-<yyyymmdd>`, `<JIRA-KEY>-<yyyymmdd>`, or `<short-slug>-<yyyymmdd>`.
8. **Where to work.**
   - Without `--worktree`: work in the current checkout. For a PR whose head branch is not checked out, ask before running `gh pr checkout`. Switch only with a clean tree; never carry uncommitted changes across branches.
   - With `--worktree`: if you are already in a linked worktree (`git rev-parse --git-dir` differs from `git rev-parse --git-common-dir`), use it as it is. Otherwise create one under `.claude/worktrees/` from the current commit, not from the default branch:
     ```sh
     git worktree add .claude/worktrees/task-loop-<id> -b task-loop/<id> HEAD     # PR source: git worktree add --detach .claude/worktrees/task-loop-<id> HEAD
     ```
     Enter it with the EnterWorktree tool, `path` = `.claude/worktrees/task-loop-<id>`. Everything after this, including the review sessions, runs inside it. For a PR source, run `gh pr checkout <n>` there. If git refuses because that branch is checked out in the main checkout, say so and ask: run without a worktree, or cancel. If the EnterWorktree tool isn't available, remove the worktree you just created (`git worktree remove`), and tell the user to start Claude Code with `claude --worktree <name>` (with the setting `worktree.baseRef: "head"`) or to run without `--worktree`; stop. A new worktree has no gitignored files such as `.env`; if the checks need them, tell the user which.
9. Set up the task folder (inside the worktree, if there is one) and keep it, and `.claude/worktrees/`, out of git without touching tracked files:
   ```sh
   mkdir -p .task-loop/<id>
   ex="$(git rev-parse --git-path info/exclude)"; mkdir -p "$(dirname "$ex")"
   for p in .task-loop/ .claude/worktrees/; do grep -qxF "$p" "$ex" 2>/dev/null || printf '\n%s\n' "$p" >> "$ex"; done
   ```
10. Record `base` = `git rev-parse HEAD`, the branch, and `worktree` (its path, or `none`).
11. Write `.task-loop/lock` containing the id. This turns the commit guard on. Write `state.md` ([templates](references/templates.md)).

## Phase 1: Intake

Write `.task-loop/<id>/task.md` from the fetched source using the template. Requirements are numbered `R1..Rn` and quote the source. For a PR, each unresolved review thread is one requirement, with `file:line` and the thread URL. Questions in review threads (no change requested) become "answer needed" items. List anything ambiguous; ask the user now if a wrong guess would be costly, in one batch.

## Phase 2: Plan

1. Read the code the task touches. For wide searches, use Explore subagents and keep only their conclusions.
2. Find the check command. Look first in `AGENTS.md`/`CLAUDE.md` for a single shared check command, then in `package.json` scripts, `Cargo.toml`, `Makefile`, or CI config. Prefer the narrowest set that covers the change: lint, typecheck, tests, build.
3. Write `plan.md` from the template. It must include an **Acceptance tests** section (the tests that will show each requirement is done, or `none` with the reason) and a **Manual verification** section (what cannot be verified automatically, with steps and the expected result, or `none`).
4. **Write the acceptance tests before any code.** Skip this only when `plan.md` says `none`: docs, comments, copy, or config with no behaviour a test can observe. Prefer tests that are hard to pass by accident: end-to-end through a real flow, property tests over generated inputs, or, for a refactor or migration, a differential test that compares the old output with the new. Put them where the repository keeps its tests (`tests/acceptance/` if it has one). If a deny rule refuses the write there (the repository protects that folder from agents), don't work around it: put them beside the other tests and say in `summary.md` that moving them into the protected folder is the user's step. Run them: a test of new behaviour must fail now, for the reason you expect; a differential test must pass. Then run `git hash-object -- <test paths>` and write `acceptance.md` (template): each test's hash, path, the requirement it proves, and its result before the code. From here on the tests are frozen, because they are the definition of done: the implementation makes them pass without editing them. If one turns out to be wrong, ask the user before changing it, then record its new hash.
5. **Find the risky paths.** Collect what the repository itself marks as risky: the "Human review required" paths in `AGENTS.md` (or `CLAUDE.md`), the paths in `CODEOWNERS` (`.github/`, root or `docs/`), and the areas `REVIEW.md` names as Important or always to check. List them all under Risks in `plan.md` ("risky here: …", or "no risky paths marked"), and record those the plan touches as `risky_paths` in `state.md`, or `none`.
6. **Choose the depth.** Recommend one from what the plan touches and how big it is, not from who wrote it:
   - `deep`: any of the `risky_paths`, auth or authorization, payments or billing, keys, signing or crypto, smart-contract or on-chain code, database migrations or schema, CI workflows, release or installer scripts, concurrency primitives, security config, or more than ~1,000 changed lines. You wrote the code, so you don't get to lower the tier: with `risky_paths`, never recommend less than `deep`.
   - `quick`: only docs, comments, copy, tests or small local edits (renames, typos, nit-level PR comments), under ~200 changed lines, and nothing from the `deep` list.
   - `standard`: everything else.

   If `--depth` was given, use it and don't ask. Otherwise ask one question: "Review depth?" with the three options, the recommended one first and marked "(Recommended)", each described by what runs (from the Depth table) in a few words, plus the reason for the recommendation in one line (for example "touches a DB migration", "touches `src/auth/`, which AGENTS.md marks for human review"). If nobody can answer (unattended run), use the recommendation and say so in `summary.md`. Record `depth` in `state.md`. The user may pick less than recommended; then name the risky paths in `summary.md`.
7. Gate. Continue without waiting unless one of these holds: `--confirm-plan` was given; there are open questions where a wrong guess is expensive; or the plan includes something hard to undo (a migration on shared data, deleting files or data, breaking a public API or contract, a major dependency upgrade). In those cases, show a short plan summary and ask, in the same AskUserQuestion call as the depth question when there is one. Whenever you ask anything in this phase, list the acceptance tests above the question (path and what each proves): they are much shorter than the diff will be, and now is the cheapest moment for the user to say they test the wrong thing.

## Phase 3: Implement

1. Implement the plan in this session. Make the acceptance tests pass without editing them; add or update other tests for changed behaviour. Keep the diff focused: no drive-by refactors or formatting of untouched code.
2. Run the checks, and the acceptance tests if the checks don't include them. Fix until they pass. If a failure is clearly unrelated to your change, note it as pre-existing; do not "fix" it silently.
3. Write `impl.md`: what changed per requirement, deviations from the plan and why, checks run and their results, and what is not verified.
4. Compare the changed files (`git diff --name-only <base>` and `git ls-files --others --exclude-standard`) with the full risky list in `plan.md` (Phase 2, step 5). If the change touches one that the plan didn't and the depth is below `deep`: when the depth was the unattended recommendation, switch to `deep`; otherwise ask once whether to switch, recommending `deep`. Update `risky_paths` and `depth` in `state.md`.

## Phase 4: Review round 1 (clean session)

Spawn a subagent of the reviewer type (ground rule 2) with exactly this message and nothing else; at `quick`, pass `model: sonnet` on the Agent call. Fill `MODE`, `DR_DEPTH` and `CR_EFFORT` from the Depth table for this round: `DR_DEPTH` is `none` when the round runs no dual-review, and `CR_EFFORT` is `none` when it runs no code-review. Fill `MODELS` from the Models paragraph, or `default` when dual-review keeps its own models. Don't pass a `name` on the Agent call: with agent teams enabled, a named subagent becomes a teammate. Don't summarize the implementation or add opinions; the reviewer reads `task.md` itself.

```
TASK_DIR: .task-loop/<id>
ROUND: 1
MODE: dual-review | code-review | dual-review+code-review
DR_DEPTH: quick | standard | deep | none
CR_EFFORT: medium | high | none
MODELS: <a,b> | default
BASE: <base sha>
CHECKS: <check command(s)>
ACCEPTANCE: .task-loop/<id>/acceptance.md | none
DUAL_REVIEW: <skill name from Phase 0>
CODE_REVIEW: <skill name from Phase 0, or none>
SCOPE: all changes vs BASE: uncommitted, staged and untracked files (excluding .task-loop/)
```

Wait for the report. It is also saved as `review-1.md`. Then:
- `BLOCKED`: show the reason and ask the user how to proceed. If the cause is that nested subagents are disabled (`CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH=1`), tell the user. With their OK, run `/<DUAL_REVIEW> <base> --fix` from this session as a fallback (its reviewers are still fresh).
- Items under "Needs user decision": ask now if they affect what later rounds review. Otherwise keep them for the final report.

## Phase 5: Run it, then manual check (only when needed)

This phase runs when `plan.md` lists manual verification, or a review report asks for it, or a step needs something only the user has (secrets, a device, an account, a running service). At `standard` and `deep` it also runs when the change alters runtime behaviour and the repository has its own verify skill (`.claude/skills/verify/SKILL.md`), even if `plan.md` lists nothing: tests pass on code that can still fail when the app runs. Run it **before the last planned round** (round 2 at `standard` and `deep`), so whatever it finds is reviewed too. At `quick`, the only planned round is round 1, so run it after that; if what it finds leads to a fix, run one more `dual-review --depth quick` round on it.

**Run the app yourself before asking**, in this order:
1. **The project's verify skill.** If the repository has `.claude/skills/verify/SKILL.md`, follow it; otherwise, if your skill list has a `verify` skill (Claude Code ships one), invoke it. For the changed behaviour: exercise the changed part, try something that should fail, and keep the output or a screenshot. Don't create a verify skill in the repository as part of the task.
2. **A device check.** If your skill list has a skill that runs the app on a device, emulator or simulator to check a change (for example a mobile PR-testing skill), and the steps are about app behaviour on a device, invoke it with the steps and expected results.

Record what each of them showed in `manual.md`. Ask the user only for what they couldn't check, or to confirm a problem they found: print numbered steps (how to run the app, what to do, the expected result), then ask with options: "Works", "Found a problem" (they describe it), "Skip manual check". On a problem, fix it in this session (it is implementation work), re-run the checks, and append to `impl.md`. Record the outcome in `manual.md`.

## Phase 6: Later rounds (each a new clean session)

Follow the Depth table. Spawn a **new** reviewer (ground rule 2) for every round (never resume an earlier one), with the same message, the next `ROUND`, and that round's `MODE`, `DR_DEPTH`, `CR_EFFORT` and `MODELS`; at `quick`, again with `model: sonnet`. After each round:
- `CLEAN` (nothing changed) or `VERIFIED` (only dual-review's verified fixes changed code): run the next round only if the Depth table says it runs *always*; otherwise go to Phase 7.
- `FIXED` (some changes are unverified): run the next round if the Depth table has one and the round count is below max rounds. Otherwise stop: the code is **not** ready. Report what changed without verification and ask the user how to proceed: accept it, run one more round, or go one depth higher.
- `BLOCKED`: ask the user.

If the final round changed files that the manual check covered, ask the user to re-run those steps.

## Phase 7: Final report, then ask about the commit

1. Verify from scratch: `git status`, `git diff --stat <base>`, run the checks and the acceptance tests once more, and run `git hash-object -- <acceptance test paths>` to confirm each matches `acceptance.md`. A test that changed without the user's OK means the code is **not** ready: say which, and ask.
2. Write `summary.md` and show the user:
   - each requirement R1..Rn: done, partly done, or not done, and where;
   - acceptance tests: unchanged and passing, changed with the user's OK, or none (and why);
   - depth (and whether the user chose it, it came from `--depth`, or the recommendation was used unattended);
   - risky paths the change touches: a person should review these before merge, because an agent's review doesn't count for them;
   - review rounds: what ran, status and number of fixes per round;
   - checks and manual checks;
   - time per phase and round, from `timings.log`:
     ```sh
     awk '$2=="start"{s[$1]=$3; if(!($1 in seen)){seen[$1]=1; o[++n]=$1}} $2=="end"{e[$1]=$3} END{for(i=1;i<=n;i++){l=o[i]; if(l in e){d=e[l]-s[l]; t+=d; printf "%-10s %3dm %02ds\n", l, d/60, d%60}} printf "%-10s %3dm %02ds\n", "total", t/60, t%60}' .task-loop/<id>/timings.log
     ```
   - open items: user decisions, non-blocking findings, pre-existing issues;
   - changed files.
3. Draft a commit message in the repository's style (`git log --oneline -15`).
4. Ask: commit with this message and these files / don't commit, leave the changes / something else. If the user asks for code changes, make them, then run one more review round (the depth's round-2 mode) before asking again.
5. On yes, in **separate** Bash calls (the hook checks the lock before each command runs):
   1. `rm -f .task-loop/lock`
   2. `git add -- <the task's files, listed explicitly>`. Never `-A` or `.`, and never `.task-loop/`.
   3. `git commit -m "<message>"`. **Never push.** Report the commit sha.
6. On no: `rm -f .task-loop/lock` and leave the tree as it is.
7. PR source: offer to draft a reply for each review thread (what changed, or the answer). Post only after an explicit yes.
8. Worktree: tell the user the worktree path and its branch (the commit, if any, is on that branch). Offer to leave the worktree with the ExitWorktree tool (`action: keep`). Never remove a worktree or its branch without an explicit yes.
9. Set `phase: done` in `state.md`.

## Reference files

- [references/intake.md](references/intake.md): source detection and fetch commands for PRs, issues, Jira, and free text.
- [references/templates.md](references/templates.md): `state.md`, `task.md`, `plan.md`, `acceptance.md`, `impl.md`, `manual.md`, `summary.md`.
