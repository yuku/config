#!/usr/bin/env bash
# Report whether CI on a PR's head has settled: every check run that started has
# finished without failing, and every required check of the base branch that has not
# reported is a gate (a check that waits for a review, approval or ready-for-review, and
# stays "Expected" on a draft). A gate is told apart by its name: GATE_PATTERN, a jq
# regex matched case-insensitively, "gate" by default. Prints JSON; "settled" is true in
# that state.
# Usage: ci-settled.sh <pr-number>
# The repository is the one of the current directory; set REPO=owner/name to override.
set -euo pipefail
pr=$1
repo=${REPO:-$(gh repo view --json nameWithOwner --jq .nameWithOwner)}
gate_pattern=${GATE_PATTERN:-gate}
read -r head base < <(gh pr view "$pr" --repo "$repo" --json headRefOid,baseRefName --jq '"\(.headRefOid) \(.baseRefName)"' 2>/dev/null)
runs=$(gh api "repos/$repo/commits/$head/check-runs" --paginate \
  --jq '.check_runs[] | {name, status, conclusion, started_at}' | jq -s '
    group_by(.name) | map(sort_by(.started_at) | last)')
required=$(gh api "repos/$repo/rules/branches/$base" \
  --jq '[.[] | select(.type == "required_status_checks") | .parameters.required_status_checks[].context]')
jq -n --arg head "$head" --arg gate "$gate_pattern" --argjson runs "$runs" --argjson required "$required" '
  ($runs | map(select(.status != "completed")) | map(.name)) as $running
  | ($runs | map(select(.status == "completed" and (.conclusion | IN("success", "skipped", "neutral") | not))) | map("\(.name) (\(.conclusion))")) as $failing
  | ($required - ($runs | map(.name))) as $missing
  | ($missing | map(select(test($gate; "i") | not))) as $missing_non_gate
  | { head: $head, settled: (($running + $failing + $missing_non_gate) | length == 0),
      running: $running, failing: $failing, waiting_gates: ($missing - $missing_non_gate),
      missing_required: $missing_non_gate }'
