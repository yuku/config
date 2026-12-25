---
name: openspec-autopilot
description: Drive one OpenSpec change in a GitHub repository to completion unattended, one PR at a time - pick the next task, open one sub-issue per tasks.md section and update the parent issue's diagram, apply it under poteto-mode, self-review, open a draft PR, follow CI and review comments until it merges, then repeat until the archive PR merges. Use when the user names an OpenSpec change and asks to apply all of it automatically (openspec change を最後まで自動で進めて, 全タスクを apply するまでループして, autopilot で進めて).
---

# openspec-autopilot

Take an OpenSpec change from its merged proposal to its merged archive PR, one PR at a
time, in series. Even where the dependency diagram allows two branches to run in
parallel, finish one PR before starting the next.

Reply to the user in Japanese. Write issues, PR bodies and review replies in Japanese.

## Starting

`pstack:poteto-mode` can only be invoked by the user, so the user starts the loop inside
it: `/pstack:poteto-mode /openspec-autopilot <change>`. Its rules then hold for the whole
loop. If this skill was started without it, stop before step 3 and ask the user to
restart that way; the state rebuild lets the loop resume where it stopped.

## Inputs and state

- The change name (`openspec/changes/<change>/`) and its parent issue: the issue the
  proposal PR names with `For #N`. Ask only if neither can be found.
- `me`: `gh api user --jq .login`. "The user" below is this login.
- Run every command from the repository's checkout: the scripts and `gh` act on the
  repository of the current directory (the scripts take `REPO=owner/name` to override).
- Keep no state of your own. At the start of every step, fetch origin/main and rebuild
  the state, so the loop survives a context compaction or a restart:
  `/Users/yuku/.claude/skills/openspec-autopilot/scripts/state.sh <change> <parent>`. It prints JSON with the tasks of `tasks.md` on
  origin/main (number, section, text, checked) and the parent's sub-issues, each with
  the PRs whose body links it (`For`, `Closes`, `Part of` and the like).
- An open sub-issue with an open PR of yours means step 6 is in progress: resume there.
  An open section sub-issue with no open PR means its section still has units left:
  resume at step 3 with the next of them, on its branch if one exists.

If the proposal PR is not merged yet, wait for it (see Waiting) before step 1.

## Sizing a task into one PR

Group `tasks.md` items into PR units by [references/pr-sizing.md](references/pr-sizing.md).
Read it at step 1 every time you build the graph.

## One sub-issue per section

The sub-issue follows the tasks.md section, not the PR. Section `1.` with tasks 1.1 to
1.8, shipped as PR 1 (1.1), PR 2 (1.2 to 1.4) and PR 3 (1.5 to 1.8), gets one sub-issue,
and all three PRs link it. Find a section's sub-issue by its body, which names the
section (step 2). Work outside every section (the archive PR, a follow-up the change
depends on) gets a sub-issue of its own. A section that already has per-PR sub-issues
from before this rule keeps them.

## The loop

### 1. Choose the next task

1. Rebuild the state. Build the PR-unit graph as the `issue-task-diagram` skill does
   (read it), using the sizing rules above.
2. Order the graph topologically and walk it in series. The next task is the first
   unit, in that order, that is not done and whose predecessors are all merged or
   closed.
3. A unit the user has to do (a production apply, a manual check in staging or
   production, a decision, access only they hold) is a **human task**. When it is
   next, make sure its section has a sub-issue (step 2) and add the user's part to it
   as a checklist item, tell the user what to do and what checking the item, or closing
   the sub-issue when nothing else is left in the section, means, and send a push notification
   (`PushNotification`, load it with ToolSearch). Then go on to the next unit that does
   not depend on it.
4. If every remaining unit waits on human tasks, wait for their items to be checked or
   their sub-issues to close (see Waiting), then go back to 1.

### 2. Find or create the section's sub-issue and update the diagram

- If the section of the chosen unit already has an open sub-issue, use it and skip to
  the diagram. Otherwise create one when the section's first unit starts.
- Create the issue and attach it to the parent with
  `/Users/yuku/.claude/skills/openspec-autopilot/scripts/create-sub-issue.sh <parent> <title> <body>`. It sets the type `Task`, assigns
  the user, and prints the new number and URL. Pass the body with ANSI-C quoting
  (`$'...'`). `DRY_RUN=1` prints what it would send.
- Keep it short. Title: what the section achieves, ending in `〜する`. Body:

  ```
  ## What

  <one or two sentences>。OpenSpec change `<change>` のセクション <N>（<N.1>〜<N.M>）。

  - [ ] <PR unit: what it does>（<task numbers>）
  - [ ] <next PR unit or the user's part>（<task numbers>）

  ## Why

  Part of #<parent>
  ```

  Add a `## Ref` only for something a reader cannot find from the change.
  The checklist is the planned split. When the split changes, update it.
- Update the parent issue's diagram with the `issue-task-diagram` skill: the unit's
  node gets the `inprogress` class and, until its PR exists, the section's sub-issue
  number.

### 3. Apply under poteto-mode

1. Branch from the latest origin/main in place (no new worktree):
   `git switch -c <short-kebab-name> origin/main`.
   In the nono sandbox, `git fetch` may print `failed to store`, `Permission denied` or
   `Interaction with the Security Server is not allowed`. These come from the credential
   helper failing to save the credential, not from the fetch: when the output also shows
   the `From https://github.com/...` ref updates, the fetch succeeded.
2. Apply tasks `<numbers>` of change `<change>` with the `openspec-apply-change` skill,
   and nothing outside them, following poteto-mode (its Feature or Refactoring
   playbook). Name the section's sub-issue in the goal.
3. If the work turns out to need a different split, stop, fix the grouping (update the
   sub-issue and the diagram), and report it.

### 4. Self-review

Run the `self-review` skill on the branch (`branch`), then apply the valid findings.
Run the tests and lints the touched packages use. Commit with the `commit-message`
skill.

### 5. Open a draft PR

- Push and open a **draft** PR with the `pull-request` skill. Link it with
  the section's sub-issue, not the parent: the parent's link limit fills up. Use
  `Closes #<sub-issue>` only on the PR that completes everything left in the section,
  so the merge closes it; use `For #<sub-issue>` while other units of the section, or
  an operation the user does after the merge, remain.
- Write the body in the sections of the repository's PR template (`.github/pull_request_template.md`
  or the like; read it each time, since its comments are the rules for each section), then apply
  `cognitive-rhythm-writing`, then proofread it with `yomiyasu`. Keep it to what a reviewer needs.
- Never mark the PR ready for review, and never merge it. The user does both.
- Update the diagram: the node gets the PR number, and the sub-issue's checklist item
  gets it too.

### 6. Follow the PR until it merges

Repeat until the PR is merged or closed:

1. Wait for an event on the PR (see Waiting): review submitted, comment created, state
   changed, merge conflict, and check suite completed while CI on the head has not
   settled.
   - CI has settled when `/Users/yuku/.claude/skills/openspec-autopilot/scripts/ci-settled.sh <pr>` prints
     `"settled": true`: every check run that started has finished without failing, and
     the required checks that never reported are only gates: checks that wait for a
     review, an approval or ready-for-review. A repository with such gates keeps them
     pending on a draft, so "no pending checks" never happens there. The script tells a
     gate by its name; when the repository names them otherwise than with "gate", set
     `GATE_PATTERN` (a case-insensitive regex).
   - The first time it settles on a head, tell the user and send a push notification:
     the PR, that CI passed, and which gates it now waits on. This is when the user
     reviews it.
   - Then drop the check suite event: reruns and bot workflows keep firing it and wake
     the loop for nothing. Add it back after the next push.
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

- Check the unit's item in the section's sub-issue. Close the sub-issue when every item
  is checked and the PR did not close it; leave it open while the section has units
  left. Update the diagram (the node becomes `done`, or `verify` if the unit's tasks
  are not checked in tasks.md).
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
  `until [ "$(gh issue view <n> --json state --jq .state)" = CLOSED ]; do sleep 600; done`.

When invoked through `/loop`, also schedule a `ScheduleWakeup` fallback of 1800 seconds
or more in case the background wait hangs.

## Reporting

At each step boundary, tell the user in one or two lines what finished and what comes
next (the sub-issue and PR numbers). Always report, without waiting to be asked: a human
task that is now blocking, a question only the user can answer, a bug found along the
way, and a change to the task grouping.
