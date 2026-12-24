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
    case familyStep
    case tabs

    /// - no Family: the cards, or the Family step once a consent is held;
    /// - a current version: the tabs; an old one: the cards;
    /// - a Family that cannot be read: the cards, whatever is held (fail closed).
    static func decide(_ read: ConsentRead, held: HeldConsent?) -> ConsentGate {
        switch read {
        case .noFamily: held == nil ? .consent : .familyStep
        case .version(let version): Consent.isCurrent(version) ? .tabs : .consent
        case .unreadable: .consent
        }
    }
}

/// The rules for a Caregiver's display name, shared by the Family step and Settings.
nonisolated enum DisplayName {
    static let maxLength = 40

    enum Result: Equatable, Sendable {
        case valid(String)
        case empty
        case tooLong

        /// The catalog key of the field error, nil when valid.
        var errorKey: String? {
            switch self {
            case .valid: nil
            case .empty: "name.error.empty"
            case .tooLong: "name.error.tooLong"
            }
        }
    }

    /// Control and invisible format characters (such as a zero-width space) are dropped, runs of whitespace and
    /// newlines become one space, and the ends are trimmed. A name with no visible character is empty; the
    /// result is required and at most `maxLength` characters.
    static func validate(_ raw: String) -> Result {
        let visible = String(String.UnicodeScalarView(raw.unicodeScalars.filter {
            $0.properties.generalCategory != .control && $0.properties.generalCategory != .format
                || $0.properties.isWhitespace
        }))
        let name = visible.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).joined(separator: " ")
        if name.isEmpty { return .empty }
        return name.count > maxLength ? .tooLong : .valid(name)
    }
}
