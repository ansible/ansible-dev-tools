# ACK workflow migration

`ansible/ansible-dev-tools` was audited for AAP-103650. Its ACK event entry
point is `.github/workflows/ack.yml`. The migration removes the privileged
PR trigger rather than requesting an event-policy exception.

## Checks and automation

- `ack.yml` runs on `pull_request` with read-only contents and PR permissions.
  It does not receive inherited secrets, check out code, or write labels.
  Existing merge-group triggers are retained and complete without PR metadata.
- As in the Portal migration, an existing `breaking`, `chore`, `feat`, or `fix`
  label passes the check. A matching conventional title or breaking-change body
  also passes while the trusted follow-up applies its labels. This deliberately
  avoids waiting for a label-write event that GitHub's token does not retrigger.
- `ack-update.yml` listens for completed ACK runs. The shared implementation
  fetches the run and current PR through GitHub's API and matches repository,
  source workflow, branch, and head SHA. Closed, stale, and ambiguous PRs are
  skipped. Canceled or unrelated source runs cannot authorize writes.
- Only the trusted follow-up gets PR write permissions. It never checks out PR
  code, restores a PR cache, or reads PR artifacts. Labels use current API data.
- The optional `BOT_PAT` or `ANSIBUDDY_BOT_PAT` enables DevTools project enrollment
  and auto-merge for Dependabot, pre-commit.ci, and Renovate bot authors. Auto-merge
  requires the validated head SHA. Missing bot credentials skip those optional
  operations; label writes use the repository token.
- Existing push workflows remain responsible for release drafts. The previous
  ACK release-update step was unreachable with its configured PR event types.

Custom `minor` and `skip-changelog` rules live only in `ack-update.yml`, passed
as trusted `extra-label-rules` inputs. One JSON object corresponds to each
original autolabeler block. Fields and patterns match with OR, as in Release
Drafter; a branch match alone was already sufficient. Matching is case
insensitive in the shared matcher. Release Drafter consumes existing labels for
release drafting; its duplicate custom autolabeler entries have been removed.
Changing to AND would tighten policy and requires a separate policy decision.

Release Drafter's pinned matcher documents the executable behavior:
[match-labels.ts](https://github.com/release-drafter/release-drafter/blob/72967cdc98ddd3160f1fc3dff619de365e137dd0/packages/autolabeler/src/match-labels.ts).

## Coverage analysis boundary

The Sonar follow-up validates the completed source run through GitHub's API and
resolves PR identity by exact repository, branch, and SHA. It no longer accepts
a PR number from an artifact or runs a PR checkout helper from downloaded data.
Coverage artifacts come only from that run and are downloaded outside the source
checkout. The scanner reads allowlisted settings staged from the default branch,
uses pinned actions, and disables dependency/SCA execution for untrusted sources.
Checkout credentials are not persisted. Only analysis runs against PR source;
no PR build, dependency install, or script executes with the scanner token.
PR and same-repository push analysis remain supported. Custom post callers
also retain their scheduled, manual, release, and merge-group source events.

## Rollout and verification

Track production evidence in
[AAP-103650](https://redhat.atlassian.net/browse/AAP-103650).
Keep AAP-103650 open until steps 2–6 have linked production evidence.
These are required rollout sign-off gates, not optional checks. The initial
caller merge installs the follower; post-merge smoke results are required
before migration sign-off. PR-branch CI cannot satisfy those gates.
PR-branch checks cannot prove the new default-branch-only trusted follower.
The PR-event ACK must be green in its own right; a successful legacy
`pull_request_target` run is not evidence for the migrated trigger.

1. Shared team-devtools PR #551 has merged. All three callers pin its reviewed
   merge commit `5c301590627b226ba341527cecedaefb00f23bf4` on shared `main`. A new trusted
   follow-up runs only after its definition exists on the default branch.
2. Smoke-test a same-repository PR and a fork PR. Verify conventional title edits,
   label additions/removals, and new commits rerun ACK, and labels are applied
   without 403 errors. Unclassified PRs must fail until classified.
3. Confirm the existing ACK required-check name and merge-queue behavior where
   configured. Verify stale runs cannot label or auto-merge a newer PR revision.
4. The shared execution job selects `environment: ack`; that keyword is not
   supported on a reusable-workflow caller job. Keep the named secret mappings,
   and verify bot-token availability/scopes, project enrollment and auto-merge
   for an eligible bot PR, or record explicit N/A if optional credentials are
   absent. Ordinary contributors must never qualify through PR content.
5. Where Sonar is configured, verify source-commit analysis and coverage on a
   fork PR and a push to the default branch. Preserve required check names.
6. Record workflow-focused checks, CI results, and post-merge smoke results in
   AAP-103650. Local mocks do not establish that production permissions, secrets,
   or required-check settings are configured correctly.

Portal migrated independently in ansible-backstage-plugins PRs #971 and #1146.
It no longer calls the shared ACK workflow in that implementation.

[GitHub workflow-run security](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#workflow_run)
