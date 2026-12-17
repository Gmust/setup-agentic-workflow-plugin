# Intake: detecting and fetching the task source

Run these in Phase 0, before the lock is written: while a run is active, the commit guard blocks every `gh api` call.

## Detect the source

| Argument | Source |
|---|---|
| `pr 123`, `https://github.com/<owner>/<repo>/pull/123` | GitHub PR review comments |
| `issue 45`, `https://github.com/<owner>/<repo>/issues/45` | GitHub issue |
| bare `123` or `#123` | Try `gh pr view 123`. If it fails, try `gh issue view 123`. If both exist, ask which one. |
| `ABC-123`, a Jira URL | Jira issue: use Atlassian MCP tools if this session has them, otherwise ask the user to paste the text |
| YouTrack URL or id | YouTrack MCP tools if present, otherwise ask for the text |
| anything else | Free-text task |

## GitHub PR

```sh
gh repo view --json owner,name --jq '.owner.login + " " + .name'
gh pr view <n> --json number,title,body,url,headRefName,baseRefName,author,reviewDecision,files
git branch --show-current     # must equal headRefName; if not, ask, then: gh pr checkout <n>
```

Unresolved review threads with their full conversation. Use `-f` for strings (`-F` would turn a repo named `2048` into a number) and `-F` only for the PR number:

```sh
gh api graphql -f owner=<owner> -f name=<repo> -F number=<n> -f query='
query($owner: String!, $name: String!, $number: Int!) {
  repository(owner: $owner, name: $name) {
    pullRequest(number: $number) {
      reviewThreads(first: 100) {
        totalCount
        nodes {
          isResolved
          isOutdated
          path
          line
          originalLine
          comments(first: 50) {
            nodes { author { login } body url createdAt }
          }
        }
      }
    }
  }
}' --jq '.data.repository.pullRequest.reviewThreads.nodes[] | select(.isResolved | not)'
```

Review summaries and the PR conversation:

```sh
gh pr view <n> --json reviews,comments --jq '
  {reviews: [.reviews[] | select(.body != "") | {author: .author.login, state, body}],
   comments: [.comments[] | {author: .author.login, body, url}]}'
```

Rules:
- One requirement per unresolved thread. Read the whole thread: later replies often narrow or change the request.
- Outdated threads (`isOutdated: true`): check whether the current code still has the problem. If it doesn't, list the thread as "already addressed" and don't change code for it.
- A thread that asks a question without requesting a change is an "answer needed" item. Change code only if the answer implies a change. Draft the reply for Phase 7.
- Include the points from review bodies with state `CHANGES_REQUESTED`.
- Skip resolved threads, approvals, praise, and CI or bot noise, unless a bot comment is actionable (for example, a linter or security finding on changed lines).
- If `totalCount` is above 100, say so; the list is truncated.

## GitHub issue

```sh
gh issue view <n> --json number,title,body,url,labels,assignees,comments
```

Take requirements and acceptance criteria from the body and from maintainers' comments. Comments that change the scope override the body; note which comment did it.

## Jira / YouTrack

Use the connected MCP tools to read the issue: summary, description, acceptance criteria, and comments. Don't change the issue (status, comments) during the run. Offer those updates in Phase 7, and only after an explicit yes.

## Free text

Use the text as the source, verbatim. If something essential is missing (which part of the app, the expected behaviour, how to reproduce a bug), ask once in a single batch before planning.
