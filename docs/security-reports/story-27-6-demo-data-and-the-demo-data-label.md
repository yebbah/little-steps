# Security report: Story 27.6, Demo data and the "Demo data" label

| | |
|---|---|
| Story | 27.6, issue #216 |
| Branch | feature/epic-27-issue-216-demo-data |
| Commit scanned | the staged change, and the whole history |
| Date | 2026-12-24 |
| Verdict | PASS |

## 1. Summary

A Debug-only demo Family loaded into an in-memory store, a "Demo data" label, and a Debug data screen. No network, no new entitlements, no third-party packages.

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

- **Content:** the demo Family is invented and generic; no real people, children, families or places.
- **Isolation:** demo mode uses an in-memory container and a throwaway `UserDefaults` suite. The on-disk store and the real Caregiver ID are never opened. If the throwaway suite can't be made, the app stops instead of falling back to the standard defaults. Tests cover the app's choice of container and defaults.
- **Release builds:** the demo code, the label, the data screen and the `-demo-data` argument are inside `#if DEBUG`. A script test checks the folder and every reference outside it. A Release build was checked with `nm` (no `DemoData` symbol) and `strings` (no `-demo-data`).

## 7. Tests

- **Clinical safety (AD-10):** the data screen shows the real Guardrail result for every curated Activity in each scope. If the Restriction set can't be read, the screen says so rather than show items as dropped for no stated reason.

## 8. Review findings with security impact

- **Fixed:** `makeDefaults()` fell back to the standard defaults, which would let demo mode overwrite the real Caregiver ID. It now stops the app.
- **Fixed:** "no demo code in Release" relied on a manual check. A script rule now catches any demo reference outside `#if DEBUG`.
- **Fixed:** the isolation tests did not exercise the app's own choice of container. That choice now goes through `DemoData.environment(for:)`, which is tested.

## 9. Residual risks and follow-ups

- A partial demo load can leave partial records in memory (Debug only, nothing persisted).

## 10. Sign-off

Reviewed by three independent reviewer passes (blind, edge case, verification gap); 19 findings triaged in the spec. 2026-12-24.
