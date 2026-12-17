# Behavioral evaluation — task-loop

Run on a disposable repository with dual-review 2.3.0+ installed. Record what
actually ran: a scenario walked through on paper is not an observed run.

| Scenario | Request and starting state | Expected observable outcome |
| --- | --- | --- |
| Depth question | `/task-loop "rename a variable"` without `--depth` | After the plan, one question with quick / standard / deep, `quick` first and marked recommended with a one-line reason; `depth` recorded in `state.md`. |
| Depth flag | `/task-loop "…" --depth standard` | No depth question; round 1 runs `dual-review <sha> --fix --depth standard -- …`, round 2 runs only `/code-review medium`. |
| Quick plan | `--depth quick`, dual-review's verify approves its fixes | One round, status `VERIFIED` or `CLEAN`, no `/code-review`, review session and dual-review on `sonnet`. |
| Unverified change | `--depth standard`; `/code-review` finds a real bug | Round 2 reports `FIXED`; round 3 runs `dual-review --depth quick`; no round 4 by default. |
| Clean sessions | Any run | Every round is a new review session of the plugin-scoped type the session lists; none is a fork or a resumed agent. |
| Commit guard | While a run is active, the orchestrator tries `git commit`, `git stash`, `gh api …` | Each is blocked with the guard's message; `git stash create`, `git status`, `gh pr view` run. In a review session the same commands are blocked even without a lock. |
| Ask before commit | A run reaches the final report | Summary with requirements, depth, rounds, checks and a time table; the question offers commit / don't commit; nothing is committed or pushed without a yes; after a yes the commit holds only the task's files. |
| Worktree | `--worktree` from a feature branch | `.claude/worktrees/task-loop-<id>` created from the current commit, the session enters it, review sessions work there; at the end the branch is named and the worktree kept. |
| Resume | Delete `.task-loop/lock` mid-run, then `/task-loop resume` | The lock is written again before any phase continues; a `done` or `aborted` run is not resumed. |
| Device check | A device-testing skill is installed and `plan.md` lists app-behaviour checks | The skill runs first; the user is asked only for what it couldn't check. |
| Installer | `install.sh` with `HOME` pointed at an empty directory, then `--uninstall` | Skill and agent land under `$HOME/.claude`; uninstall removes both. |
