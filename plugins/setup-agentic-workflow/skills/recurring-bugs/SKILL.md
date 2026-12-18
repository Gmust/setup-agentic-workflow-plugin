---
name: recurring-bugs
description: "Find the problems that keep coming back in code review: go through review comments and reverts on the last 50 merged pull requests with gh, keep the problems that came up in at least two of them, and for each one CI and REVIEW.md don't cover yet, propose a test, a lint rule, or one REVIEW.md line, with links to the pull requests. Proposals only; changes nothing. Use when the user asks what keeps slipping through review, what to add to REVIEW.md, or for the periodic review-mining run every few weeks. GitHub repositories; run it locally, since gh pr doesn't reach GitHub from cloud sessions."
argument-hint: "[number of merged pull requests, default 50]"
allowed-tools: Bash(gh pr list *), Bash(gh pr view *), Bash(gh repo view *), Bash(git log *)
---

# Recurring bugs

## Current state (generated now)

Repository: !`gh repo view --json nameWithOwner -q .nameWithOwner 2>/dev/null || echo "gh unavailable, signed out, or not a GitHub repository"`
Review rules and CI: !`ls REVIEW.md AGENTS.md CLAUDE.md .github/workflows 2>/dev/null || echo none`

Read-only. The point is that the same bug doesn't get through twice: each
proposal gives the reviewer or the gate what it lacked. How many pull requests:
`$ARGUMENTS`, or 50.

1. **Merged pull requests:** `gh pr list --state merged --limit <n> --json
   number,title,url`. If `gh` can't reach the repository, stop and say why.
2. **What reviewers said, and what was undone.** For each pull request,
   `gh pr view <number> --json reviews,comments` for review summaries and the
   conversation; inline review comments with
   `gh api repos/<owner>/<repo>/pulls/<number>/comments --paginate`, read-only:
   never with `-X`, `-f`, `-F`, `--field` or `--input`. Reverts:
   `git log --oneline --grep '^Revert' -n 200`, and merged pull requests whose
   title starts with "Revert".
3. **Group by the problem, not the wording:** the same class of bug (a missing
   null check on API input, a migration without a down step, a test that hits
   the network). Keep a group only if it shows up in at least two different
   pull requests. Leave out bot output and pure style unless it led to a fix.
4. **Drop what is already covered:** a CI step or lint rule that would catch it
   today (read `.github/workflows/` and the lint config), or a line in
   `REVIEW.md` or `AGENTS.md` that names it.
5. **Propose one thing per problem**, in this order of preference: a test that
   fails on the bug, a lint rule, or, only when neither can catch it, one line
   for `REVIEW.md` in its existing style (with its reason).

Then print the list and stop:

```
- <problem, one line> — #12 <url>, #31 <url>
  Proposal: <test | lint rule | REVIEW.md line>: <what, and where it goes>
```

Change no file and post nothing. Ask which proposals to apply. A `REVIEW.md`
line goes in through agent-entrypoints' rules for that file; a test or lint
rule is ordinary work for the user to start. With nothing that came up twice,
say so and how many pull requests were read.
