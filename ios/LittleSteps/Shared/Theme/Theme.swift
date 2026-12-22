import SwiftUI

/// The Playroom design tokens as SwiftUI values (DESIGN.md). Feature code reads colours, type, spacing and
/// shapes from here and never hard-codes them; `ThemeUsageTests` scans the source for literals.
/// Everything is flat: there is no shadow token. Pixel values in DESIGN.md are read as points.
enum Theme {
    // MARK: Colour

    /// One case per DESIGN.md light colour token. The raw value is the token name, which is also the
    /// asset-catalog colour name (`Resources/Assets.xcassets/Colors`); the `-dark` twin is that colour's
    /// dark appearance. `ThemeTokenTests` compares the set with DESIGN.md.
    enum ColorToken: String, CaseIterable {
        case floor
        case card
        case ink
        case inkSoft = "ink-soft"
        case inkDisabled = "ink-disabled"
        case outline
        case outlineStrong = "outline-strong"
        case selected
        case pressed
        case tipSurface = "tip-surface"
        case scrim
        case action
        case actionForeground = "action-foreground"
        case block
        case blockForeground = "block-foreground"
        case domainJointAttention = "domain-joint-attention"
        case domainCommunication = "domain-communication"
        case domainMotorImitation = "domain-motor-imitation"
        case domainPlay = "domain-play"
        case domainRegulation = "domain-regulation"
        case domainSensory = "domain-sensory"
        case domainOther = "domain-other"
        case careTeam = "care-team"
        case careTeamSoft = "care-team-soft"
        case parentProposed = "parent-proposed"
        case parentProposedSoft = "parent-proposed-soft"
        case danger
        case dangerForeground = "danger-foreground"
        case attention
        case attentionSoft = "attention-soft"
        case maskCover = "mask-cover"
        case maskCoverForeground = "mask-cover-foreground"
        case focusRing = "focus-ring"
    }

    static func color(_ token: ColorToken) -> Color {
        Color(token.rawValue)
    }

    // MARK: Type

    /// The CSS weight scale (100 ultraLight … 900 black) in SwiftUI and UIKit form: the one place weights map.
    static func weightScale(_ css: Int) -> (swiftUI: Font.Weight, uiKit: UIFont.Weight) {
        let scale: [(Font.Weight, UIFont.Weight)] = [
            (.ultraLight, .ultraLight), (.thin, .thin), (.light, .light), (.regular, .regular), (.medium, .medium),
            (.semibold, .semibold), (.bold, .bold), (.heavy, .heavy), (.black, .black),
        ]
        return scale[min(max((css + 50) / 100, 1), 9) - 1]
    }

    /// The Dynamic Type text style a type token scales with (DESIGN.md › Typography).
    enum TextStyle: String, CaseIterable {
        case largeTitle = "Large Title"
        case title1 = "Title 1"
        case title3 = "Title 3"
        case body = "Body"
        case callout = "Callout"
        case subheadline = "Subheadline"
        case footnote = "Footnote"

        var uiKit: UIFont.TextStyle {
            switch self {
            case .largeTitle: .largeTitle
            case .title1: .title1
            case .title3: .title3
            case .body: .body
            case .callout: .callout
            case .subheadline: .subheadline
            case .footnote: .footnote
            }
        }
    }

    /// One case per DESIGN.md type token. Sizes are points at the default Dynamic Type size (rem × 16).
    enum TypeToken: String, CaseIterable {
        case display
        case title
        case heading
        case sectionLabel = "section-label"
        case body
        case bodySm = "body-sm"
        case cue
        case label
        case meta

        /// Default size in points.
        var size: CGFloat {
            switch self {
            case .display: 36
            case .title: 24
            case .heading: 20
            case .sectionLabel: 13
            case .body: 17
            case .bodySm: 14
            case .cue: 19
            case .label: 15
            case .meta: 13
            }
        }

        /// CSS weight (100 to 900).
        var weight: Int {
            switch self {
            case .display, .title, .heading: 800
            case .sectionLabel, .label: 700
            case .cue: 600
            case .body, .bodySm, .meta: 400
            }
        }

        /// Line height as a multiple of the size.
        var lineHeight: CGFloat {
            switch self {
            case .display: 1.08
            case .title: 1.15
            case .heading: 1.25
            case .sectionLabel: 1.3
            case .body, .bodySm: 1.55
            case .cue: 1.35
            case .label: 1.3
            case .meta: 1.4
            }
        }

        /// Letter spacing in em.
        var letterSpacing: CGFloat {
            switch self {
            case .display: -0.02
            case .title: -0.01
            case .sectionLabel: 0.04
            default: 0
            }
        }

        var textStyle: TextStyle {
            switch self {
            case .display: .largeTitle
            case .title: .title1
            case .heading, .cue: .title3
            case .body: .body
            case .label: .callout
            case .bodySm: .subheadline
            case .sectionLabel, .meta: .footnote
            }
        }

        var fontWeight: Font.Weight { Theme.weightScale(weight).swiftUI }

        /// The size in points at a Dynamic Type size: the designed size scaled with the text style's metrics.
        func scaledSize(for dynamicTypeSize: DynamicTypeSize) -> CGFloat {
            UIFontMetrics(forTextStyle: textStyle.uiKit)
                .scaledValue(for: size, compatibleWith: UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize)))
        }

        /// Extra space between lines so the line height matches the token.
        func lineSpacing(for dynamicTypeSize: DynamicTypeSize) -> CGFloat {
            let scaled = scaledSize(for: dynamicTypeSize)
            let natural = UIFont.systemFont(ofSize: scaled, weight: Theme.weightScale(weight).uiKit).lineHeight
            return max(0, scaled * lineHeight - natural)
        }

        func tracking(for dynamicTypeSize: DynamicTypeSize) -> CGFloat {
            scaledSize(for: dynamicTypeSize) * letterSpacing
        }
    }

    // MARK: Spacing, radius, targets, lines (points)

    enum spacing {
        /// No space (items that touch, such as a Stepper's buttons and dividers).
        static let none: CGFloat = 0
        static let s1: CGFloat = 4
        static let s2: CGFloat = 8
        static let s3: CGFloat = 12
        static let s4: CGFloat = 16
        static let s5: CGFloat = 24
        static let s6: CGFloat = 32
        static let s7: CGFloat = 48
        static let gutter: CGFloat = 16
        static let marginMobile: CGFloat = 16
        static let contentMax: CGFloat = 720
    }

    enum radius {
        static let sm: CGFloat = 12
        static let md: CGFloat = 16
        static let lg: CGFloat = 20
        static let xl: CGFloat = 28
        /// Fully rounded ends (buttons, chips, badges).
        static let full: CGFloat = 9999
    }

    enum target {
        static let min: CGFloat = 48
        static let button: CGFloat = 52
        static let mark: CGFloat = 72
    }

    /// Press and motion values. Not DESIGN.md tokens: the pressed opacity of the filled buttons and the
    /// duration of the short ease every control uses (instant under Reduce Motion).
    enum motion {
        static let pressedOpacity: Double = 0.8
        static let duration: Double = 0.15
    }

    enum line {
        static let outline: CGFloat = 1
        static let focus: CGFloat = 2
        static let focusOffset: CGFloat = 2
    }

    // MARK: Appearance

    /// The caregiver's choice of appearance (System, Light, Dark), stored under `Prefs.appearance`.
    enum Appearance: String, CaseIterable {
        case system, light, dark

        /// `nil` follows the system setting.
        var colorScheme: ColorScheme? {
            switch self {
            case .system: nil
            case .light: .light
            case .dark: .dark
            }
        }

        /// A stored string; an unknown value falls back to `system`.
        init(stored: String) {
            self = Appearance(rawValue: stored) ?? .system
        }
    }
}
