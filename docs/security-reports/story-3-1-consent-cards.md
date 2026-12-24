# Security report: Story 3.1, Consent cards

| | |
|---|---|
| Story | 3.1, issue #219 |
| Branch | feature/epic-3-issue-219-consent-cards |
| Commit scanned | the staged change, and the whole history |
| Date | 2026-12-24 |
| Verdict | PASS |

## 1. Summary

The consent cards, the "Consent not given" state and re-consent. No network, no new entitlements, no third-party packages.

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

- **Before consent:** nothing about the Family is written before "I agree". A held consent lives in memory only.
- **Device flag:** the only thing kept is `consentCardsShown`, a boolean in the app's defaults that holds no Family or personal data. A test checks it is the only key added. In demo mode it lives in the throwaway suite.
- **Audit:** re-consent records a `consentGiven` event with IDs and a timestamp only.
- **Copy:** the cards say plainly that nothing is sent to a server and there is no account. Card 2 makes no claim about phones without on-device AI.

## 7. Tests

- **Privacy (spine AD-2):** a held agree writes no record. The gate fails closed: if the Family can't be read, the cards show and no held consent is handed out.

## 8. Review findings with security impact

- **Fixed:** an unreadable Family read as "no Family", which would skip the cards. The gate now fails closed.
- **Fixed:** the flag was written in an initializer that SwiftUI may run more than once. It is now set only when the cards first show.

## 9. Residual risks and follow-ups

- #249: no test checks the focus move and the save-failure line on screen yet. They come with the Story 3.3 tour.

## 10. Sign-off

Reviewed by three independent reviewer passes (blind, edge case, verification gap); 18 findings triaged in the spec. 2026-12-24.
