# Security report: Story 3.2, Create the Family and your display name

| | |
|---|---|
| Story | 3.2, issue #220 |
| Branch | feature/epic-3-issue-220-create-family |
| Commit scanned | the staged change, and the whole history |
| Date | 2026-12-25 |
| Verdict | PASS |

## 1. Summary

The Family step, Family creation from the held consent, the Today first-run line, and the display name and week start in Settings. No network, no new entitlements, no third-party packages.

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

- **Personal data:** the display name is the only personal detail asked for: no email, no surname. The name is limited to 40 visible characters, and the store checks this, not just the screen.
- **Before "Continue":** the consent is held in memory only. A killed app keeps nothing, and the next launch starts at the cards.
- **Atomic create:** the Family, the Caregiver and both audit events are saved together or not at all. Tests check that nothing is left behind after a failure.
- **Audit:** `consentGiven`, `familyCreated` and `displayNameChanged` hold IDs and timestamps only, never the name.

## 7. Tests

- **Privacy (spine AD-2):** no Family data exists before "Continue". The gate fails closed when the store can't be read.
- **Attribution (AD-2):** records keep the Caregiver ID, so a rename shows on older records. A test resolves an older event to the new name.

## 8. Review findings with security impact

- **Fixed:** the 40-character limit was enforced only on the screen. The store now validates every name.
- **Fixed:** a held consent whose version is not current could be saved. It is now refused.
- **Fixed:** invisible or multi-line names passed validation. They are now normalised, or refused as empty.

## 9. Residual risks and follow-ups

- The first-launch path is not yet checked on screen. That comes with the Story 3.3 tour (#221) and #249.

## 10. Sign-off

Reviewed by three independent reviewer passes (blind, edge case, verification gap); 28 findings triaged in the spec. 2026-12-25.
