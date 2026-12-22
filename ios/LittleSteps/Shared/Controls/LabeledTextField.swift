import SwiftUI

/// A text field with its label above it (DESIGN.md `text-field`): card fill, 1pt `outline-strong` edge,
/// `md` radius, at least 48pt high, `body` type. The placeholder is never the label. An error shows below
/// in ink with a leading glyph and is part of the field's accessibility hint. Dictation is the system's.
struct LabeledTextField: View {
    let labelKey: String
    var placeholderKey: String?
    @Binding var text: String
    var errorKey: String?
    var axis: Axis = .horizontal

    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.spacing.s2) {
            Text(Copy.string(labelKey))
                .themeFont(.label)
                .foregroundStyle(Theme.color(.ink))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
            TextField(text: $text, prompt: placeholderKey.map { Text(Copy.string($0)) }, axis: axis) {
                Text(Copy.string(labelKey))
            }
                .themeFont(.body)
                .foregroundStyle(Theme.color(.ink))
                .padding(.horizontal, Theme.spacing.s3)
                .padding(.vertical, Theme.spacing.s2)
                .focused($isFocused)
                .frame(maxWidth: .infinity, minHeight: Theme.target.min, alignment: .leading)
                .contentShape(RoundedRectangle(cornerRadius: Theme.radius.md))
                .onTapGesture { isFocused = true }
                .background(Theme.color(.card), in: RoundedRectangle(cornerRadius: Theme.radius.md))
                .overlay { RoundedRectangle(cornerRadius: Theme.radius.md).stroke(Theme.color(.outlineStrong), lineWidth: Theme.line.outline) }
                .accessibilityLabel(Copy.string(labelKey))
                .accessibilityHint(ControlText.fieldHint(errorKey: errorKey))
            if let errorKey {
                HStack(alignment: .firstTextBaseline, spacing: Theme.spacing.s2) {
                    Image(systemName: "exclamationmark.circle").accessibilityHidden(true)
                    Text(Copy.string(errorKey))
                }
                .themeFont(.bodySm)
                .foregroundStyle(Theme.color(.ink))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
            }
        }
        .onChange(of: errorKey) { _, newValue in
            if let newValue { AccessibilityNotification.Announcement(Copy.string(newValue)).post() }
        }
    }
}
