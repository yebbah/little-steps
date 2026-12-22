# Changelog: Epic 26 release note points at the squash commit

| | |
|---|---|
| Issue | Epic 26 #194 |
| Kind | docs (release note) |
| Origin | CONTRIBUTING › Finishing an epic, step 3 |
| Branch | docs/epic-26-release-note-commit |
| Commits | the hash is in the pull request |
| Date | 2026-12-22 |
| Security report | [change-epic-26-release-note-commit.md](../security-reports/change-epic-26-release-note-commit.md) |

## Summary

The Epic 26 release note was generated before its last pull request (#234) was squash-merged. Its `Commit` row and last "Changes" entry now name the squash commit `e615f8c` on `main`, so the epic can be tagged.

## Added

None.

## Changed

- `docs/release-notes/epic-26-iphone-foundation.md`: `Commit` row and the last "Changes" entry.
- `.specs/implementation-artifacts/deferred-work.md`: #224, #228 and #230 removed (closed by Story 26.6). The remaining manual VoiceOver checks from #228 and #230 moved to #233, which is retitled.

## Fixed

None.

## Removed or deprecated

None.

## Security

Docs only. See [the security report](../security-reports/change-epic-26-release-note-commit.md).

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

Not applicable (docs change). `deploy/release-notes.sh check --strict` and `deploy/check-records.sh` pass.

## Deferred and known issues

The manual VoiceOver pass is #233 (Epic 24). #226 stays open for `Services/` and Info.plist strings.
