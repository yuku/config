---
name: issue-task-diagram
description: Draw an OpenSpec change's tasks.md as a mermaid flowchart grouped into PR units, and put it in the "### タスクの依存関係" section of the GitHub issue the change belongs to, or refresh that diagram as PRs merge. Use when asked to visualize an OpenSpec change in an issue (openspec change を issue に mermaid で可視化して, タスクの依存関係を図にして, issue の図を更新して), sometimes naming another issue whose diagram is the model.
---

# issue-task-diagram

Draw `openspec/changes/<change>/tasks.md` of the current repository as a mermaid
flowchart of PR units, and write it into the body of the issue the change implements.
When the user names an issue whose diagram is the model, read its "### タスクの依存関係"
section before the first diagram of a session (`gh issue view <n> --json body --jq .body`)
and follow it where it differs from the rules below. `gh` commands here act on the
repository of the current directory.

Paths starting with `../openspec-autopilot/` are relative to this skill's folder, the
folder of this SKILL.md: that skill sits next to this one.

## Inputs

- The issue number. If not given, take it from the `For #N` line of the PR that added the
  change.
- The change name. If not given, take the change whose proposal PR names the issue
  (`gh pr list --state all --search "<issue> in:body"`), or the
  change on the current branch.

Read `tasks.md`, `design.md` (Migration Plan and Decisions that order the work), and
`proposal.md` from origin/main when the change is merged there, otherwise from the
working tree.

## Gather status

0. `../openspec-autopilot/scripts/state.sh <change> <issue>`
   prints the tasks on origin/main and the sub-issues with their PRs; use it when the
   issue has sub-issues.
1. List the sub-issues of the issue (`gh api repos/{owner}/{repo}/issues/<n>/sub_issues`)
   and the PRs that name them. List the PRs for the issue: `gh pr list --state all --search
   "<issue> in:body" --json number,title,state,body`. Also search by the change name. A
   PR's body or title usually names the task numbers it covers; when it does not, match
   it by the files it touches (`gh pr view <n> --json files`).
2. For each task, record its PR (if any), the PR state, and whether `tasks.md` has it
   checked.

## Build the graph

- Cut the work into PR units by
  `../openspec-autopilot/references/pr-sizing.md`.
- One node per PR unit. Tasks that ship in one PR share a node; a task with no PR yet
  goes in the node of the PR it is expected to ship with, judged from tasks.md and
  design.md. A task that is an operation or a check rather than a code change (apply,
  deploy, verify in staging or production, look something up) is its own node in
  stadium shape `(["..."])`.
- Label: what the PR does in a short Japanese phrase, then the task numbers in full-width
  parentheses, then the PR number: `["ad hoc read pool を足す（2.1〜2.4）#45100"]`. Before
  a PR exists, use the sub-issue number of its section (or of the unit, for work outside
  every section) if there is one; omit the number when there is neither. Join task numbers with `、` and ranges with `〜`.
- One `subgraph` per tasks.md section, titled with what the section achieves in plain
  Japanese, not its number. Ids: short uppercase letters plus a digit (`P1`, `T1`).
- Always include `s(((Start)))`, `e(((End)))`, and the proposal PR as
  `o["openspec propose #N"]`. `s --> o`, then `o` to the first nodes of the work.
- Edges come from real dependencies: a task that uses what another adds, the order the
  Migration Plan states, and "after X" wording in tasks.md. Do not chain sections just
  because they are numbered in order; leave independent work parallel. Put the reason on
  an edge only when it is not obvious (`-->|"apply してから"|`).
- Work outside the change that the issue depends on or that ships with it (a follow-up
  PR named in tasks.md's Workflow follow-up, another change that must archive first) is
  a node outside every subgraph, with its issue or PR number when it has one.
- End with an archive node (`AR["archive"]`, or `AR["Purpose を直して archive"]` when
  tasks.md says the Purpose must be edited by hand) `--> e`. Every node must reach `e`.
- Status classes, attached with `:::` on the node or on a bare `ID:::class` line placed
  before the edges as below:

  ```
  classDef done stroke:#f96,fill:#ffcdb4,color:#1f2328
  classDef inprogress stroke:#049535,fill:#9ede82,color:#1f2328
  classDef verify stroke:#1f6feb,fill:#b6d7ff,color:#1f2328
  ```

  `done` is a merged PR whose tasks are checked, or a human task whose checklist item or sub-issue is
  closed; `verify` is a merged PR whose tasks are not checked yet; `inprogress` is an
  open PR, or the unit the open section sub-issue is working on now. Nodes with neither get no class. Define only
  the classes the diagram uses.

## Mermaid pitfalls

- Quote every label with `"`. Use full-width `（）` in labels; ASCII parentheses inside
  a quoted label are fine, but `#` followed by digits must stay inside the quotes.
- No `"` inside a label. Use `「」` instead.
- A node id is declared once with its label; later references use the bare id.
- `A & B --> C` is fine; do not put `&` on both sides with labels.

## Write the issue

1. Fetch the body: `gh issue view <n> --json body --jq .body`, and
   save it in the scratchpad.
2. Put the section at the end of the issue's `## What`, after any subsections already
   there and right before the next `##` heading; at the end of the body when there is no
   `## What`. When `### タスクの依存関係` already exists, replace the section (its intro
   sentence and the mermaid block) and leave everything else byte for byte.
3. Intro sentence, then the block:

   ```
   ### タスクの依存関係

   OpenSpec change `<change>` の `tasks.md` を、PR の単位にまとめた図。括弧の中はタスクの番号。
   ```

   Add one sentence when the diagram uses `verify` (青は、PR はマージ済みだが
   `tasks.md` の確認がまだ済んでいないタスク。) or when a node needs context a reader
   cannot get from its label.
4. Update: `gh api -X PATCH repos/{owner}/{repo}/issues/<n> -f body="$(cat <file>)"`.
   Then fetch the body again and confirm that only the section changed
   (`diff` against the saved copy).
5. Report the issue URL and the diagram's nodes that have no PR yet, in Japanese.
