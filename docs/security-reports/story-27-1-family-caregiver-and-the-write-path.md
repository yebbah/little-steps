# Security report: Story 27.1, Family, Caregiver and the write path

| | |
|---|---|
| Story | 27.1, issue #211 |
| Branch | feature/epic-27-issue-211-family-caregiver-write-path |
| Commit scanned | the staged change, and the whole history |
| Date | 2026-12-22 |
| Verdict | PASS |

## 1. Summary

The first SwiftData models (Family, Caregiver, AuditEvent), the write path, the revision helper and the calendar logic. All data stays on the phone. No network, no new entitlements, no third-party packages.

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

- **Audit log:** `AuditEvent` stores IDs, a raw enum string and timestamps only, never content or names (spine AD-5, §5).
- **Caregiver name:** `Caregiver.displayName` is the only personal text, and it stays in the on-phone store. It is not logged.
- **Device ID:** `localCaregiverID` is a random UUID in `UserDefaults`. It is not a device identifier.
- **Tests:** they use invented values only ("Caregiver A").

## 7. Tests

The new negative tests cover:

- a second Family is refused;
- blank input writes nothing;
- a failed save keeps no Caregiver ID;
- a nested failure saves nothing;
- writes outside the Store path are caught by `ArchitectureTests`.

## 8. Review findings with security impact

- **Fixed:** a fetch error could let a second Family be created. The check now throws on a fetch error inside the save.
- **Fixed:** views could reach the model context through `@Environment(\.modelContext)` without the architecture test noticing. That is now flagged.
- **Deferred (#236):** losing the local Caregiver ID blocks writes. This is availability, not confidentiality.

## 9. Residual risks and follow-ups

- #236 (recovery of the local Caregiver ID).
- The architecture rules are source scans and can miss unusual forms. Code review remains the backstop.

## 10. Sign-off

Reviewed by three independent reviewer passes (blind, edge case, verification gap); 37 findings triaged in the spec. 2026-12-22.
