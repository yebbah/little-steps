# Changelog: Epic 3 rewritten (first launch, consent and the Family on this phone)

| | |
|---|---|
| Issue | Epic 3 #4 |
| Kind | docs (epic and stories, for review) |
| Origin | Step 6 of the sprint change proposal of 2026-12-22 |
| Branch | docs/epic-03-first-launch |
| Commits | the hash is in the pull request |
| Date | 2026-12-22 |
| Security report | [change-epic-03-first-launch.md](../security-reports/change-epic-03-first-launch.md) |

## Summary

Epic 3 rewritten for the iPhone with three stories: consent cards (3.1); create the Family and your display name (3.2); first-launch routing and the demo boundary (3.3).

## Added

- `.specs/planning-artifacts/epics/epic-03-first-launch-consent.md`.

## Changed

- The web Epic 3 file is marked superseded.
- Epic index: Epic 3 links its new file, its summary is rewritten, and the FR-1 coverage line names Epics 3, 27 and 28.

## Fixed

None.

## Removed or deprecated

None.

## Security

Planning document only. See [the security report](../security-reports/change-epic-03-first-launch.md).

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

Not applicable (planning change). `deploy/check-records.sh` passes.

## Deferred and known issues

- Story sub-issues are created when the maintainer approves the epic.
