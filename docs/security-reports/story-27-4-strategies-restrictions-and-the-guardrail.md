# Security report: Story 27.4, Strategies, Restrictions and the Guardrail

| | |
|---|---|
| Story | 27.4, issue #214 |
| Branch | feature/epic-27-issue-214-strategies-restrictions-guardrail |
| Commit scanned | the staged change, and the whole history |
| Date | 2026-12-22 |
| Verdict | PASS |

## 1. Summary

The clinical safety check (spine AD-10): Strategy and Restriction models, the live Restriction set, and the pure `Guardrail`. All data stays on the phone. No network, no new entitlements, no third-party packages.

## 2. Scan result

- `deploy/security-scan.sh secrets` (staged): pass.
- `LS_SECRETS_SCOPE=history deploy/security-scan.sh secrets`: pass.

## 3. Exceptions

No change.

## 4. Container images

None.

## 5. Supply chain

No new dependency. The case files moved from YAML to JSON so that no parser package is needed.

## 6. Secrets and data handling

- **Restriction and Strategy text:** stays in the on-phone store. It is not logged.
- **Audit log:** the new audit kinds store IDs, a raw enum string and timestamps only.
- **Tests:** they use invented text only.

## 7. Tests

The Guardrail fails closed. These are tested:

- a curated or AI item is dropped when it matches, and when the Restriction set is unavailable;
- an AI item is dropped even with no match until the scope step exists (Epic 13);
- a prescribed item is never dropped, only flagged;
- a cached result is invalid as soon as any Restriction or "avoid" sensitivity changes, because the version moves in the same save;
- all 18 web guardrail cases pass with their expected results unchanged. The JSON copies were checked equal to the original YAML.

## 8. Review findings with security impact

- **Fixed:** singular and plural forms reduced to different stems, so "No headaches" did not catch "headache" (and the same for prizes, potatoes, knives, leaves). The matcher now uses one canonical stem on both sides, and 16 pairs are tested both ways.
- **Fixed:** an edit that only changed wording could silently detach a Restriction from its Goals and erase its avoid terms. Those fields are now required on every edit.
- **Fixed:** two reads turned a failed fetch into "no Restrictions". They now throw.
- **Fixed:** most lead-in phrasings had no test. Each is now tested.

## 9. Residual risks and follow-ups

- Matching is deterministic text matching. It can miss a Restriction phrased in words the item does not use, for example a synonym. Avoid terms are the Caregiver's tool for that, and the AI scope step (Epic 13) adds a second check.
- Over-matching (two different words sharing a stem) drops more items, which is the safe direction.

## 10. Sign-off

Reviewed by three independent reviewer passes (blind, edge case, verification gap); 25 findings triaged in the spec. 2026-12-22.
