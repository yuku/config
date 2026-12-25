#!/usr/bin/env bash
# Print the state of an OpenSpec change as JSON: its tasks on origin/main, and the
# parent issue's sub-issues with the PRs that name each one.
# Usage: state.sh <change> <parent-issue> [repo-dir]
# The repository is the one of the current directory; set REPO=owner/name to override.
set -euo pipefail
change=$1 parent=$2 dir=${3:-.}
repo=${REPO:-$(gh repo view --json nameWithOwner --jq .nameWithOwner)}

tasks=$(git -C "$dir" show "origin/main:openspec/changes/$change/tasks.md" 2>/dev/null |
  python3 -c '
import json, re, sys
section, out = None, []
for line in sys.stdin:
    if line.startswith("## "):
        section = line[3:].strip()
    m = re.match(r"\s*- \[([ xX])\] (\d+(?:\.\d+)*) (.*)", line)
    if m:
        out.append({"number": m[2], "checked": m[1] != " ", "section": section, "text": m[3].strip()})
print(json.dumps(out, ensure_ascii=False))
' || echo null)

subs=$(gh api "repos/$repo/issues/$parent/sub_issues" --paginate \
  --jq '[.[] | {number, title, state, assignees: [.assignees[].login]}]' | jq -s 'add // []')

with_prs=$(echo "$subs" | jq -c '.[]' | while read -r sub; do
  n=$(echo "$sub" | jq -r .number)
  prs=$(gh pr list --repo "$repo" --state all --search "$n in:body" \
    --json number,title,state,isDraft,url,headRefName,body \
    --jq "[.[] | select(.body | test(\"(?i)(for|closes|close|fixes|fix|resolves|part of) #$n\\\\b\")) | del(.body)]")
  echo "$sub" | jq --argjson prs "$prs" '. + {prs: $prs}'
done | jq -s .)

jq -n --arg change "$change" --argjson parent "$parent" \
  --argjson tasks "$tasks" --argjson subs "$with_prs" \
  '{change: $change, parent: $parent, tasks_on_main: $tasks, sub_issues: $subs}'
