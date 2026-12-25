#!/usr/bin/env bash
# List a PR's review threads as JSON, with each thread's first author and whether that
# author is an AI reviewer. Unresolved threads only, unless --all is given.
# Usage: review-threads.sh <pr-number> [--all]
# The repository is the one of the current directory; set REPO=owner/name to override.
set -euo pipefail
pr=$1 all=${2:-}
repo=${REPO:-$(gh repo view --json nameWithOwner --jq .nameWithOwner)}
query='query($owner: String!, $name: String!, $pr: Int!, $after: String) {
  repository(owner: $owner, name: $name) {
    pullRequest(number: $pr) {
      reviewThreads(first: 100, after: $after) {
        pageInfo { hasNextPage endCursor }
        nodes {
          id isResolved isOutdated path line
          comments(first: 50) {
            nodes { databaseId author { login __typename } body url createdAt }
          }
        }
      }
    }
  }
}'
gh api graphql --paginate -f owner="${repo%%/*}" -f name="${repo#*/}" -F pr="$pr" -f query="$query" \
  --jq '.data.repository.pullRequest.reviewThreads.nodes[]' |
  jq -s --arg all "$all" '
    def ai: .__typename == "Bot"
      or (.login | test("(?i)copilot|devin|claude|coderabbit|github-actions|\\[bot\\]$"));
    [ .[]
      | select($all == "--all" or (.isResolved | not))
      | (.comments.nodes[0].author // {login: "ghost", __typename: "User"}) as $first
      | { id, isResolved, isOutdated, path, line,
          author: $first.login, ai: ($first | ai),
          url: .comments.nodes[0].url,
          comments: [ .comments.nodes[] | {id: .databaseId, author: (.author.login // "ghost"), ai: ((.author // {login: "ghost", __typename: "User"}) | ai), body, createdAt} ] } ]'
