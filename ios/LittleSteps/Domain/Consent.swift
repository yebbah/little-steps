import Foundation

/// The consent text's version (spine AD-2). A Family is current when its `consentVersion` equals `currentVersion`;
/// anything else, including empty, is old and asks again.
nonisolated enum Consent {
    static let currentVersion = "1"

    static func isCurrent(_ version: String) -> Bool { version == currentVersion }
}

/// A consent given before any Family exists. It is held in memory only, for the Family step (Story 3.2).
nonisolated struct HeldConsent: Equatable, Sendable {
    let version: String
    let agreedAt: Date
}

/// What the store says about the Family's consent, for the launch gate.
nonisolated enum ConsentRead: Equatable, Sendable {
    case noFamily
    case version(String)
    /// The Family could not be read.
    case unreadable
}

/// Which screen the launch gate shows (the pure decision `RootView` asks; Story 3.3 folds it into `LaunchRoute`).
nonisolated enum ConsentGate: Equatable, Sendable {
    case consent
    case tabs

    /// Cards for an old version, and when the Family cannot be read (fail closed). The tabs for a current version,
    /// and for no Family until Story 3.2 adds the Family step.
    static func decide(_ read: ConsentRead) -> ConsentGate {
        switch read {
        case .noFamily: .tabs
        case .version(let version): Consent.isCurrent(version) ? .tabs : .consent
        case .unreadable: .consent
        }
    }
}
