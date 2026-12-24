#!/usr/bin/env bash
# Resolve a review thread by its node id (the "id" from review-threads.sh).
# Usage: resolve-thread.sh <thread-id>
set -euo pipefail
gh api graphql -f id="$1" -f query='mutation($id: ID!) {
  resolveReviewThread(input: {threadId: $id}) { thread { id isResolved } }
}' --jq '.data.resolveReviewThread.thread'
