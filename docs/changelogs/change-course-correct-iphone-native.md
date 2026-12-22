# Changelog: sprint change to a native iPhone app

| | |
|---|---|
| Issue | Epics #194, #195, #196 (new); Epic 25 #178 and the web-only issues closed as superseded |
| Kind | docs (planning change) |
| Origin | Maintainer decision, 2026-12-21 and 2026-12-22 |
| Branch | docs/course-correct-iphone-native |
| Commits | the hash is in the pull request |
| Date | 2026-12-22 |
| Security report | [change-course-correct-iphone-native.md](../security-reports/change-course-correct-iphone-native.md) |

## Summary

LittleSteps becomes a native iPhone app, built like the maintainer's Finmo app: SwiftUI, Swift 6, iOS 27, all data on the phone in SwiftData, one Caregiver per Family in v1, no server. The approved sprint change proposal records the decisions, their costs (no co-caregiver, no multi-Family pilot until the paid Apple program) and the replan. The web and Java stack is archived under the tag `archive/web-stack`.

## Added

- `.specs/planning-artifacts/sprint-change-proposal-2026-12-22.md`, approved.
- Epics 26 (iPhone foundation), 27 (domain model on the device) and 28 (sharing a Family, P2, parked) in the epic index and as GitHub issues #194–#196.
- The tag `archive/web-stack` on the finished Epic 25 commit, which keeps the whole web and Java stack recoverable.

## Changed

- Epic index: Epics 1, 2 and 25 superseded, Epic 10 retired, Epic 3 renamed for the device, a new build order (26, 27, 3, 7, 8, 9, 11, 12, 13, 4, 5, 6, 14, 15, 16, 17, then P2).
- `sprint-status.yaml`: new statuses `superseded` and `retired`; Epics 26 and 27 added; Epic 3's old stories removed.
- `deferred-work.md`: only the five items that carry over to the iPhone app stay (#86, #87, #110, #111, #119); the others are closed as superseded.
- CONTRIBUTING: Epics 26–28 are issues #194–#196.

## Fixed

None.

## Removed or deprecated

- Deprecated, removed in Story 26.1: `backend/`, `frontend/`, `deploy/`, the web CI jobs and `security/exceptions.yaml`. Until then they stay on `main` unchanged. The SPEC, PRD, architecture spine and UX still describe the web design until they are updated (proposal, section 5); the proposal wins where they disagree.

## Security

Planning documents only; no code, dependency or image changes. The scan fails on findings that were already on `main` and belong to the code this change retires. See [the security report](../security-reports/change-course-correct-iphone-native.md).

## Operations impact

| Area | What changes | README section |
|---|---|---|
| Setup | reviewed, no change (the README is rewritten in Story 26.1) | — |
| Development | reviewed, no change | — |
| Release | reviewed, no change | — |
| Deployment | reviewed, no change | — |

## After you pull

Nothing to do.

## Tests

Not applicable (planning change). `deploy/check-records.sh` passes; the sprint status YAML parses.

## Deferred and known issues

- The SPEC, PRD, architecture spine, UX and epic files are updated in the next steps of the proposal (section 5).
