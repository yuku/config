---
name: openspec-autopilot
description: Drive one OpenSpec change in hq-jp/monorepo to completion unattended, one PR at a time - pick the next task, open a sub-issue and update the parent issue's diagram, apply it under poteto-mode, self-review, open a draft PR, follow CI and review comments until it merges, then repeat until the archive PR merges. Use when the user names an OpenSpec change and asks to apply all of it automatically (openspec change を最後まで自動で進めて, 全タスクを apply するまでループして, autopilot で進めて).
---

# openspec-autopilot

Take an OpenSpec change from its merged proposal to its merged archive PR, one PR at a
time, in series. Even where the dependency diagram allows two branches to run in
parallel, finish one PR before starting the next.

Reply to the user in Japanese. Write issues, PR bodies and review replies in Japanese.

## Inputs and state

- The change name (`openspec/changes/<change>/`) and its parent issue: the issue the
  proposal PR names with `For #N`. Ask only if neither can be found.
- `me`: `gh api user --jq .login`. "The user" below is this login.
- Keep no state of your own. At the start of every step, fetch origin/main and rebuild
  the state, so the loop survives a context compaction or a restart:
  `/Users/yuku/.claude/skills/openspec-autopilot/scripts/state.sh <change> <parent>`. It prints JSON with the tasks of `tasks.md` on
  origin/main (number, section, text, checked) and the parent's sub-issues, each with
  the PRs whose body links it (`For`, `Closes`, `Part of` and the like).
- An open sub-issue with an open PR of yours means step 6 is in progress: resume there.
  An open sub-issue with no PR means resume at step 3 on its branch, or create the
  branch.

If the proposal PR is not merged yet, wait for it (see Waiting) before step 1.

## Sizing a task into one PR

Group `tasks.md` items into PR units by [references/pr-sizing.md](references/pr-sizing.md).
Read it at step 1 every time you build the graph.

## The loop

### 1. Choose the next task

1. Rebuild the state. Build the PR-unit graph as the `issue-task-diagram` skill does
   (read it), using the sizing rules above.
2. Order the graph topologically and walk it in series. The next task is the first
   unit, in that order, that is not done and whose predecessors are all merged or
   closed.
3. A unit the user has to do (a production apply, a manual check in staging or
   production, a decision, access only they hold) is a **human task**. When it is
   next, create its sub-issue (step 2) assigned to the user, tell the user what to do
   and what closing the sub-issue means, and send a push notification
   (`PushNotification`, load it with ToolSearch). Then go on to the next unit that does
   not depend on it.
4. If every remaining unit waits on human tasks, wait for their sub-issues to close
   (see Waiting), then go back to 1.

### 2. Create the sub-issue and update the diagram

- Create the issue and attach it to the parent with
  `/Users/yuku/.claude/skills/openspec-autopilot/scripts/create-sub-issue.sh <parent> <title> <body>`. It sets the type `Task`, assigns
  the user, and prints the new number and URL. Pass the body with ANSI-C quoting
  (`$'...'`). `DRY_RUN=1` prints what it would send.
- Keep it short. Title: what the PR does, ending in `〜する`. Body:

  ```
  ## What

  <one or two sentences>。OpenSpec change `<change>` の <task numbers>。

  ## Why

  Part of #<parent>
  ```

  Add a `## Ref` only for something a reader cannot find from the change.
- Update the parent issue's diagram with the `issue-task-diagram` skill: the unit's
  node gets the sub-issue number and the `inprogress` class.

### 3. Apply under poteto-mode

1. Branch from the latest origin/main in place (no new worktree):
   `git switch -c <short-kebab-name> origin/main`.
   In the nono sandbox, `git fetch` may print `failed to store`, `Permission denied` or
   `Interaction with the Security Server is not allowed`. These come from the credential
   helper failing to save the credential, not from the fetch: when the output also shows
   the `From https://github.com/...` ref updates, the fetch succeeded.
2. Invoke `pstack:poteto-mode` with the task: apply tasks `<numbers>` of change
   `<change>` with the `openspec-apply-change` skill, and nothing outside them. Pass
   the sub-issue number as the goal's reference.
3. If the work turns out to need a different split, stop, fix the grouping (update the
   sub-issue and the diagram), and report it.

### 4. Self-review

Run the `self-review` skill on the branch (`branch`), then apply the valid findings.
Run the tests and lints the touched packages use. Commit with the `commit-message`
skill.

### 5. Open a draft PR

- Push and open a **draft** PR with the `pull-request` skill. Link it with
  the sub-issue, not the parent: the parent's link limit fills up. Use
  `Closes #<sub-issue>` when this PR completes everything the sub-issue asks for, so the
  merge closes it; use `For #<sub-issue>` when work for it remains after this PR (a
  follow-up PR, or an operation the user does after the merge).
- Write the body, then apply `cognitive-rhythm-writing`, then proofread it with
  `yomiyasu`. Keep it to what a reviewer needs.
- Never mark the PR ready for review, and never merge it. The user does both.
- Update the diagram: the node gets the PR number.

### 6. Follow the PR until it merges

Repeat until the PR is merged or closed:

1. Wait for an event on the PR (see Waiting): review submitted, comment created, state
   changed, check suite completed, merge conflict.
2. Read the current state: `gh pr checks`, the unresolved review threads with
   `/Users/yuku/.claude/skills/openspec-autopilot/scripts/review-threads.sh <pr>` (each thread's `id`, `path`, `line`, comments, and `ai`:
   whether its first author is an AI reviewer), PR comments (`gh pr view <pr> --comments`),
   and mergeability.
3. If a CI run is still in progress, wait for it to finish before pushing anything, so
   all fixes go out in one push.
4. Handle, in one batch:
   - **CI failures**: find the root cause and fix it. A flaky failure is rerun once
     (`gh run rerun --failed`) and named in your report.
   - **Comments from the user**: address each one, push, and reply in the thread with
     what changed and the commit. Do not resolve the thread.
   - **Comments from AI reviewers** (threads with `ai: true`; for PR comments, an author
     that is a GitHub App or a known bot such as Copilot, Devin, Claude or CodeRabbit): judge each on its merits. Fix the valid
     ones; for the rest, reply with the reason you are not changing it. Push, reply with
     the commit, then resolve the thread with `/Users/yuku/.claude/skills/openspec-autopilot/scripts/resolve-thread.sh <thread id>`.
   - **Comments from other humans** (usually after the user marks the PR ready):
     address them as for the user's comments, and do not resolve.
   - **Merge conflicts**: rebase on origin/main and resolve; force-push with
     `--force-with-lease` to this PR's branch only.
   - A comment that asks for something outside the unit: reply that it becomes a
     follow-up, and report it to the user.
5. A question only the user can answer (a product decision, a reviewer disagreement you
   cannot settle on the merits): ask the user and send a push notification, and keep
   handling the rest.

### 7. After the merge

- Close the sub-issue if the PR did not close it. Update the diagram (the node becomes
  `done`, or `verify` if the unit's tasks are not checked in tasks.md).
- If the merged PR archived the change, report the finished change to the user and
  stop.
- Otherwise go back to step 1.

## Waiting

Never poll in the foreground. Wait in a background command, which re-invokes you when
it exits:

- A PR: `gh event listen --resource <pr url> --event <types> --timeout 60m`, run with
  `run_in_background: true`. When it exits (an event, or status 8 on timeout), read the
  PR's current state; events can repeat or be missed while reconnecting.
- A sub-issue or anything else without events: a background loop that checks the state
  every 10 minutes and exits when it changes, for example
  `until [ "$(gh issue view <n> --repo hq-jp/monorepo --json state --jq .state)" = CLOSED ]; do sleep 600; done`.

When invoked through `/loop`, also schedule a `ScheduleWakeup` fallback of 1800 seconds
or more in case the background wait hangs.

## Reporting

At each step boundary, tell the user in one or two lines what finished and what comes
next (the sub-issue and PR numbers). Always report, without waiting to be asked: a human
task that is now blocking, a question only the user can answer, a bug found along the
way, and a change to the task grouping.
