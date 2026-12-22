import Foundation

/// The Family defaults seeded when the Family is created (PRD §3). Stored as data, so later edits are the
/// Caregiver's own words; these are not String Catalog keys.
nonisolated enum DefaultCareTerms {
    /// Prompt Levels, most to least support.
    static let promptLevels: [String] = [
        "Full physical", "Partial physical", "Model", "Gestural", "Verbal", "Independent",
    ]

    static let statusTerms: [String] = [
        "Achieved", "Achieved in some Contexts", "Partially achieved", "Not yet observed",
    ]
}
