import SwiftUI

/// The four button styles (DESIGN.md `button-primary`, `-secondary`, `-quiet`, `-danger`). Labels use the
/// `label` type, wrap and never truncate; the height is at least `Theme.target.button` (quiet:
/// `Theme.target.min`). Pressed is the `pressed` token (secondary, quiet) or lower opacity (filled).
struct LSButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, quiet, danger }

    let kind: Kind
    var fullWidth = false
    /// Draws the disabled look while the button stays enabled, focusable and tappable (the typed Destructive confirm).
    var looksDisabled = false

    func makeBody(configuration: Configuration) -> some View {
        LSButtonBody(kind: kind, fullWidth: fullWidth, looksDisabled: looksDisabled, configuration: configuration)
    }
}

private struct LSButtonBody: View {
    let kind: LSButtonStyle.Kind
    let fullWidth: Bool
    let looksDisabled: Bool
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var enabled
    private var isEnabled: Bool { enabled && !looksDisabled }

    private var isFilled: Bool { kind == .primary || kind == .danger }
    private var shape: AnyShape {
        kind == .quiet ? AnyShape(RoundedRectangle(cornerRadius: Theme.radius.sm)) : AnyShape(Capsule())
    }
    private var minHeight: CGFloat { kind == .quiet ? Theme.target.min : Theme.target.button }

    private var foreground: Color {
        guard isEnabled else { return Theme.color(.inkDisabled) }
        switch kind {
        case .primary: return Theme.color(.actionForeground)
        case .secondary: return Theme.color(.action)
        case .quiet: return Theme.color(.inkSoft)
        case .danger: return Theme.color(.dangerForeground)
        }
    }

    private var fill: Color {
        if !isEnabled { return kind == .quiet ? .clear : Theme.color(.card) }
        switch kind {
        case .primary: return Theme.color(.action)
        case .danger: return Theme.color(.danger)
        case .secondary: return configuration.isPressed ? Theme.color(.pressed) : Theme.color(.card)
        case .quiet: return configuration.isPressed ? Theme.color(.pressed) : .clear
        }
    }

    private var border: Color? {
        if kind == .quiet { return nil }
        if !isEnabled { return Theme.color(.outlineStrong) }
        return kind == .secondary ? Theme.color(.action) : nil
    }

    var body: some View {
        configuration.label
            .themeFont(.label)
            .foregroundStyle(foreground)
            .multilineTextAlignment(.center)
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Theme.spacing.s5)
            .padding(.vertical, Theme.spacing.s3)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: minHeight)
            .background(fill, in: shape)
            .overlay { if let border { shape.stroke(border, lineWidth: Theme.line.outline) } }
            .opacity(isFilled && isEnabled && configuration.isPressed ? Theme.motion.pressedOpacity : 1)
            .contentShape(shape)
            .lsAnimation(value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == LSButtonStyle {
    static var lsPrimary: LSButtonStyle { LSButtonStyle(kind: .primary) }
    static var lsSecondary: LSButtonStyle { LSButtonStyle(kind: .secondary) }
    static var lsQuiet: LSButtonStyle { LSButtonStyle(kind: .quiet) }
    static var lsDanger: LSButtonStyle { LSButtonStyle(kind: .danger) }

    static func lsPrimary(fullWidth: Bool) -> LSButtonStyle { LSButtonStyle(kind: .primary, fullWidth: fullWidth) }
    static func lsSecondary(fullWidth: Bool) -> LSButtonStyle { LSButtonStyle(kind: .secondary, fullWidth: fullWidth) }
    static func lsQuiet(fullWidth: Bool) -> LSButtonStyle { LSButtonStyle(kind: .quiet, fullWidth: fullWidth) }
    static func lsDanger(fullWidth: Bool) -> LSButtonStyle { LSButtonStyle(kind: .danger, fullWidth: fullWidth) }
    static func lsDanger(fullWidth: Bool, looksDisabled: Bool) -> LSButtonStyle {
        LSButtonStyle(kind: .danger, fullWidth: fullWidth, looksDisabled: looksDisabled)
    }
}
