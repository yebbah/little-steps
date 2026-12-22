# Reviewer gate: iPhone spine, 2026-12-22

Run sequentially by the authoring agent (no subagents were requested). `lint_spine.py`: 0 findings.

## Rubric walker

- Covers FR-1 to FR-19 in the capability map. Pass.
- Operational envelope: runtime, install, CI, data location and backup are decided; distribution and sharing deferred with reasons. Pass.
- Every AD has an enforceable rule. AD-1 is enforced by `ArchitectureTests`; AD-14 by a backup-coverage test; AD-15 by the tone test. Pass.

## Adversary (two compliant units that still diverge)

| # | Hole | Fix |
| --- | --- | --- |
| 1 | Completing a session must update Library ranking: two Stores, two saves, half-saved state possible. | AD-4: shared main context; only the outermost Store method saves. |
| 2 | Revision shape unspecified: one builder writes diffs, another snapshots. | AD-5: `<Aggregate>Revision` with a full snapshot. |
| 3 | `restrictionSet` version unspecified: `ChildStore` edits sensitivities without invalidating cached checks. | AD-10: `Family.restrictionSetVersion`, incremented by any Store changing a Restriction or sensitivity. |
| 4 | "Delete everything" could miss records not reachable from the Family. | AD-13: cascade from Family; AD-14 delete names drafts, originals, bookmark, preferences. |
| 5 | Consent text changes with no re-consent rule. | AD-2: consent version stored; a new version asks again. |

## Verification

- Xcode 27.2, Swift 6.4.2, XcodeGen 2.48.0 and the iOS 27.2 simulator: checked on the maintainer's Mac. Finmo `project.yml` read for the settings.
- Foundation Models: WWDC26 says the framework can now target cloud providers, so AD-11 forbids any provider other than the on-device `SystemLanguageModel`. `@Generable` guided generation exists since WWDC25; no iOS 27 change confirmed.
- SwiftData `VersionedSchema` / `SchemaMigrationPlan`: available since iOS 17; no iOS 27 change found.
- Open: the GitHub-hosted macOS runner's Xcode version (Deferred, Story 26.1); the gitleaks version (pinned in Story 26.1).

## Reconcile inputs

SPEC constraints (privacy, tone, speed, resilience, accessibility, language, observability, supply chain, release notes, demo data), CAP-5 retention and the PRD §5 backup note all land in an AD, a convention or Deferred. Nothing dropped.
