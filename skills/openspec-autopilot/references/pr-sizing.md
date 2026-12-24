# Sizing work into PRs

A PR is cut by intent, not by line count: one PR carries one concern that can be
reviewed and merged on its own, and leaves the system working. Group `tasks.md` items
into PR units with these rules; when they conflict with how tasks.md groups items, these
win and the PR body says so.

- **A new concept goes in by layer.** Domain first: define the repository with
  `postgres=omit` and stop the infrastructure at inmemory, so the domain is designed on
  its own terms. Then the application layer, checking that domain knowledge does not
  leak into it; when the domain behaviour is small, domain and application can share a
  PR. Then API and infrastructure (postgres, GraphQL).
- **Each stage proves itself.** A domain PR must be judgeable alone, with its behaviour
  shown by tests; needing infrastructure to judge it suggests an anaemic model. An
  application PR should carry a `testscenario` integration test through the usecase
  (it runs on inmemory persistence, before postgres exists).
- **Adding the n+1th instance of an existing kind goes in one PR.** Splitting it into
  fractions hides the intent.
- **If the n+1th needs the shared part generalized, do that first** in its own PR (an
  interface, a shared helper), then add the instance.
- **A bug fix found along the way is its own PR.** Do not mix it into an extension or
  an addition. Record it as a follow-up instead of adding it to the PR at hand.
- **Changing how n existing instances are implemented happens to all n at once,**
  unless n is too large to move in one go; then move them one by one and accept the
  inconsistency meanwhile.
- **Do not over-split.** When in doubt, ask whether the work only rides on what exists
  (one PR) or needs a new support under it (split the support out).
- As a smell test, more than about 500 changed lines or 20 changed files, excluding
  generated files, lock files and mocks, means checking again whether the PR holds
  more than one concern. Size alone is not a reason to split a single mechanical
  change.
