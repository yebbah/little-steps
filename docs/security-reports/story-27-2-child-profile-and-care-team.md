# Security report: Story 27.2, Child Profile and Care Team

| | |
|---|---|
| Story | 27.2, issue #212 |
| Branch | feature/epic-27-issue-212-child-profile-care-team |
| Commit scanned | the staged change, and the whole history |
| Date | 2026-12-22 |
| Verdict | PASS |

## 1. Summary

New SwiftData models and Stores for the Child Profile and the Care Team. All data stays on the phone. No network, no new entitlements, no third-party packages.

## 2. Scan result

- `deploy/security-scan.sh secrets` (staged): pass.
- `LS_SECRETS_SCOPE=history deploy/security-scan.sh secrets`: pass.

## 3. Exceptions

No change.

## 4. Container images

None.

## 5. Supply chain

No new dependency.

## 6. Secrets and data handling

- **Child Profile:** a nickname and an optional age band; no real name or date of birth (FR-2). Interests, materials, sensitivities and engagement notes are free text kept only in the on-phone store.
- **Care Team:** no name is needed. A role, discipline, setting and optional display label are stored.
- **Audit log:** the new audit kinds store IDs, a raw enum string and timestamps only, never profile or Care Team text.
- **Logging:** nothing in these Stores is logged.
- **Tests:** they use invented values only ("Nickname A").

## 7. Tests

- **Safety:** the Restriction version goes up whenever a sensitivity or its "avoid" flag changes, so later safety checks cannot use a stale set (AD-10).
- **Negative tests:** blank or invalid input writes nothing, and a failure part-way through a save rolls the whole save back.

## 8. Review findings with security impact

- **Fixed:** the tests did not pin that rewording a sensitivity raises the Restriction version. They now do.
- **Fixed:** a fetch error inside a Care Team write could silently copy no terms. The write now fails instead.

## 9. Residual risks and follow-ups

- Free text could contain a real name if a Caregiver types one. The forms (Epic 4) carry the guidance copy.
- #240 (Prompt Level reorder) has no security impact.

## 10. Sign-off

Reviewed by three independent reviewer passes (blind, edge case, verification gap); 32 findings triaged in the spec. 2026-12-22.
