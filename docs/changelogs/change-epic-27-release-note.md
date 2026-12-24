# Changelog: Epic 27 release note finalized

| | |
|---|---|
| Issue | Epic 27 #195 |
| Kind | docs (release note) |
| Origin | CONTRIBUTING › Finishing an epic, step 3 |
| Branch | docs/epic-27-release-note |
| Commits | the hash is in the pull request |
| Date | 2026-12-24 |
| Security report | [change-epic-27-release-note.md](../security-reports/change-epic-27-release-note.md) |

## Summary

The Epic 27 release note was drafted in Story 27.6 before its pull request (#247) was squash-merged. It is now final: `Status: done`, the `Commit` row names the squash commit `f1b0b99` on `main`, Story 27.6 names PR #247, and Test results list every suite. The epic can be tagged `epic-27`.

## Added

None.

## Changed

- `docs/release-notes/epic-27-domain-model-on-device.md`: Status, `Commit` row, PR #247, the secret-scan line, and the full Test results table.

## Fixed

None.

## Removed or deprecated

None.

## Security

Docs only. See [the security report](../security-reports/change-epic-27-release-note.md).

## Operations impact

| Area | What changes | README section |
|---|---|---|
| Setup | reviewed, no change | — |
| Development | reviewed, no change | — |
| Release | reviewed, no change | — |
| Deployment | reviewed, no change | — |

## After you pull

Nothing to do.

## Tests

Not applicable (docs change). `deploy/release-notes.sh check --strict` and `deploy/check-records.sh` pass.

## Deferred and known issues

Unchanged: #236, #240, #244 and #245, listed in the release note.
