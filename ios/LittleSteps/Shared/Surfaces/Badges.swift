import SwiftUI

/// A full-radius pill in `meta` type that grows with its text.
private struct Pill: View {
    let textKey: String
    let foreground: Color
    let fill: Color
    var border: Color?

    var body: some View {
        Text(Copy.string(textKey))
            .themeFont(.meta)
            .foregroundStyle(foreground)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Theme.spacing.s3)
            .padding(.vertical, Theme.spacing.s1)
            .background(fill, in: Capsule())
            .overlay { if let border { Capsule().stroke(border, lineWidth: Theme.line.outline) } }
    }
}

/// Where a record came from (DESIGN.md `source-badge-*`): text on a soft tint, never colour only.
struct SourceBadge: View {
    enum Source {
        case careTeam, parentProposed

        var textKey: String {
            switch self {
            case .careTeam: "surface.sourceCareTeam"
            case .parentProposed: "surface.sourceProposed"
            }
        }
    }

    let source: Source

    init(_ source: Source) { self.source = source }

    var body: some View {
        switch source {
        case .careTeam:
            Pill(textKey: source.textKey, foreground: Theme.color(.careTeam), fill: Theme.color(.careTeamSoft))
        case .parentProposed:
            Pill(textKey: source.textKey, foreground: Theme.color(.parentProposed), fill: Theme.color(.parentProposedSoft))
        }
    }
}

/// Marks AI-made text (DESIGN.md `ai-label`): a neutral outlined pill.
struct AILabel: View {
    static let textKey = "surface.aiSuggested"

    var body: some View {
        Pill(textKey: Self.textKey, foreground: Theme.color(.inkSoft), fill: Theme.color(.floor), border: Theme.color(.outline))
    }
}
