# Services

Platform services: logging, backup, the on-device model, reminders (spine AD-11, AD-14, AD-16, AD-17).

- `StoreContext`: the one write path, owner of the main `ModelContext`. `FamilyStore`: the Family, Caregiver and week start. `ChildStore`: the Child Profile and its sensitivities. `CareTeamStore`: Care Team Members, Prompt Levels and mappings, Status Vocabulary. `GoalStore`: Goal Periods (with a lineage choice per Goal), Goals, Strategies and Restrictions, and `restrictionSet()`, the live set the Guardrail checks against (any Restriction change increments `Family.restrictionSetVersion` in the same save). `RevisionLog`: shared revision helper.
- `ContentLibrary`: the curated Activities, Cues and Coach Tips from `Resources/Content/`. It reads the JSON once, is read-only, never writes to SwiftData, and returns only items that pass `Guardrail.check` against the live Restriction set (`{ try goalStore.restrictionSet() }`, called on every read; if it throws, nothing is returned). `UUIDv5` (CryptoKit) makes each item's `id` from its slug.

## The write path (spine AD-4)

Views never insert, delete, save or set properties on a saved `@Model`; they edit a draft and call a Store. Every Store method runs inside `StoreContext.perform { attribution in … }`, which fixes the Caregiver and time once, nests (a Store may call another Store's method), saves once at the outermost call, and rolls everything back if any depth throws, even when an outer body catches the error. Bodies are synchronous and never suspend. `performBootstrap` is the same without needing a Caregiver; only `createFamily` (the first Family) uses it. `ArchitectureTests` enforces this and that only `Domain/FamilyCalendar.swift` uses `Calendar`.
