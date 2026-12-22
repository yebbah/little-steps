# Models

SwiftData models and their versioned schemas (spine AD-13). Version 1 holds `Family`, `Caregiver` and `AuditEvent` (Story 27.1); the rest of Epic 27 adds its models to it. Each Family-owned record stores `familyID` and a relationship to `Family`; enums are stored as raw strings with a typed accessor.
