# Security report: Story 27.5, Curated content in the app

| | |
|---|---|
| Story | 27.5, issue #215 |
| Branch | feature/epic-27-issue-215-curated-content |
| Commit scanned | the staged change, and the whole history |
| Date | 2026-12-23 |
| Verdict | PASS |

## 1. Summary

A bundled starter library (Activities, Cues, Coach Tips) and the read-only `ContentLibrary` that filters it through the Guardrail. No network, no new entitlements, no third-party packages. CryptoKit (an Apple framework) computes the UUIDv5 IDs.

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

- **Content:** invented and generic; no real people, children, families, places or brands.
- **Store:** curated content is never written to the store. Only Family records will reference it by ID and content version.
- **Logging:** a load failure logs a fault with no content.

## 7. Tests

- **Clinical safety (AD-10):** every returned item passes `Guardrail.check` against the live Restriction set. An unavailable set returns nothing. Each text part of an Activity is checked. Every read needs a scope, so a Goal's Restrictions cannot be skipped by a forgotten argument.
- **Content safety:** the validator rejects food as material, physical-prompting wording, medical words and tone failures. It requires a safety note on Activities that use water, bubbles, cloth or small objects.

## 8. Review findings with security impact

- **Fixed:** Cues of a dropped Activity could be read. They are now returned only for an Activity that passes the Guardrail.
- **Fixed:** the "what to observe" text was shown but not checked. It is now part of the checked text.
- **Fixed:** reads defaulted to the Family scope, which would skip Goal Restrictions on a Goal screen. The scope is now required.
- **Fixed:** Activities with water, bubbles, cloth or small objects had no supervision guidance. Each now has a safety note, and the validator requires one.

## 9. Residual risks and follow-ups

- #244: the content has not been reviewed by a qualified professional. It must be before v1 is used with real routines.
- The content-rule checks are word lists. They catch common wordings, not every phrasing, so the professional review is the real gate.

## 10. Sign-off

Reviewed by three independent reviewer passes (blind, edge case, verification gap); 24 findings triaged in the spec. 2026-12-23.
