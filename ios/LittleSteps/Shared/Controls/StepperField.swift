import SwiftUI

/// A number with "−" and "+" (DESIGN.md `stepper`): card fill, a 1pt `outline-strong` edge and dividers,
/// `md` radius, at least 48pt high. For VoiceOver the whole control is one adjustable element: its label is
/// the field label and its value is the number. At accessibility text sizes the label stacks above the control.
struct StepperField: View {
    let labelKey: String
    /// Catalog key of the unit noun in "Fewer %@" / "More %@" (for example `unit.minutes`); nil uses the label.
    var unitKey: String?
    @Binding var value: Int
    var minimum = 0
    var maximum: Int?
    /// Asked before "−" lowers the value to the proposed number; false refuses it (a paired Stepper's Tried).
    var allowsDecrement: (Int) -> Bool
    var onRefusedDecrement: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(
        labelKey: String,
        unitKey: String? = nil,
        value: Binding<Int>,
        minimum: Int = 0,
        maximum: Int? = nil,
        allowsDecrement: @escaping (Int) -> Bool = { _ in true },
        onRefusedDecrement: @escaping () -> Void = {}
    ) {
        self.labelKey = labelKey
        self.unitKey = unitKey
        _value = value
        self.minimum = minimum
        self.maximum = maximum
        self.allowsDecrement = allowsDecrement
        self.onRefusedDecrement = onRefusedDecrement
    }

    private var subject: String { ControlText.subject(unitKey: unitKey, labelKey: labelKey) }

    private func decrease() {
        let next = StepperRules.decrement(value, min: minimum)
        guard next < value else { return }
        if allowsDecrement(next) { value = next } else { onRefusedDecrement() }
    }

    private func increase() {
        let next = StepperRules.increment(value, max: maximum)
        if next > value { value = next }
    }

    private func stepButton(symbol: String, label: String, disabledLook: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .themeFont(.label)
                .foregroundStyle(Theme.color(disabledLook ? .inkDisabled : .action))
                .frame(minWidth: Theme.target.min, minHeight: Theme.target.min)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var divider: some View {
        Rectangle().fill(Theme.color(.outlineStrong)).frame(width: Theme.line.outline)
    }

    private var control: some View {
        HStack(spacing: Theme.spacing.none) {
            stepButton(
                symbol: "minus",
                label: ControlText.stepperFewer(value: value, minimum: minimum, subject: subject),
                disabledLook: StepperRules.isAtMinimum(value, min: minimum),
                action: decrease
            )
            divider
            Text(String(value))
                .themeFont(.body)
                .monospacedDigit()
                .foregroundStyle(Theme.color(.ink))
                .padding(.horizontal, Theme.spacing.s3)
                .frame(minWidth: Theme.target.min, minHeight: Theme.target.min)
                .fixedSize()
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Copy.string(labelKey))
                .accessibilityValue(ControlText.stepperValue(value: value, minimum: minimum, maximum: maximum))
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: increase()
                    case .decrement: decrease()
                    @unknown default: break
                    }
                }
            divider
            stepButton(
                symbol: "plus",
                label: ControlText.stepperMore(value: value, maximum: maximum, subject: subject),
                disabledLook: StepperRules.isAtMaximum(value, max: maximum),
                action: increase
            )
        }
        .frame(minHeight: Theme.target.min)
        .background(Theme.color(.card), in: RoundedRectangle(cornerRadius: Theme.radius.md))
        .overlay { RoundedRectangle(cornerRadius: Theme.radius.md).stroke(Theme.color(.outlineStrong), lineWidth: Theme.line.outline) }
        .clipShape(RoundedRectangle(cornerRadius: Theme.radius.md))
        .fixedSize()
        .lsAnimation(value: value)
    }

    private var label: some View {
        Text(Copy.string(labelKey))
            .themeFont(.label)
            .foregroundStyle(Theme.color(.ink))
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityHidden(true)
    }

    var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Theme.spacing.s2) {
                    label
                    control
                }
            } else {
                HStack(spacing: Theme.spacing.s3) {
                    label
                    Spacer(minLength: Theme.spacing.s3)
                    control
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }
}
