# Models

SwiftData models and their versioned schemas (spine AD-13). Version 1 holds `Family`, `Caregiver` and `AuditEvent` (Story 27.1), `ChildProfile`, `Sensitivity`, `CareTeamMember`, `PromptLevel`, `PromptLevelMapping`, `StatusVocabularyTerm` and the two revision models `ChildProfileRevision` and `CareTeamMemberRevision` (Story 27.2), `GoalPeriod`, `Goal` and `GoalRevision` (Story 27.3); the rest of Epic 27 adds its models to it. Each Family-owned record stores `familyID` and a relationship to `Family`; enums are stored as raw strings with a typed accessor.
