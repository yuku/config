#!/usr/bin/env bash
# Create a Task issue assigned to the current user and attach it to a parent issue as a
# sub-issue. Prints the new issue's number and URL as JSON.
# Usage: create-sub-issue.sh <parent-issue> <title> <body>
# Set DRY_RUN=1 to print what would be sent without creating anything.
# The repository is the one of the current directory; set REPO=owner/name to override.
set -euo pipefail
parent=$1 title=$2 body=$3
repo=${REPO:-$(gh repo view --json nameWithOwner --jq .nameWithOwner)}
me=$(gh api user --jq .login)

if [ "${DRY_RUN:-}" = 1 ]; then
  parent_id=$(gh api "repos/$repo/issues/$parent" --jq .id)
  jq -n --arg title "$title" --arg body "$body" --arg me "$me" --argjson parent "$parent" --argjson parent_id "$parent_id" \
    '{dry_run: true, parent: $parent, parent_id: $parent_id, title: $title, body: $body, assignee: $me, type: "Task"}'
  exit 0
fi

issue=$(gh api "repos/$repo/issues" -f title="$title" -f body="$body" -f type=Task \
  -f "assignees[]=$me" --jq '{id, number, html_url}')
id=$(echo "$issue" | jq .id)
# The sub-issue API takes the issue's numeric id, not its number.
gh api "repos/$repo/issues/$parent/sub_issues" -F sub_issue_id="$id" --silent
echo "$issue" | jq '{number, url: .html_url}'
