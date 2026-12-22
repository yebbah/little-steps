import SwiftUI

enum ConfirmRules {
    /// The word the typed variant asks for.
    static let requiredWord = "DELETE"

    /// Lets the confirm closure run at most once per presentation (a double tap must not run it twice).
    struct Gate {
        private(set) var hasFired = false

        /// True the first time only.
        mutating func tryFire() -> Bool {
            if hasFired { return false }
            hasFired = true
            return true
        }
    }

    /// What pressing the Danger button does.
    enum Outcome: Equatable {
        case confirm
        case focusFieldAndShowInstruction
    }

    /// True when `text`, trimmed of whitespace, equals `required` exactly (case-sensitive).
    static func matches(_ text: String, required: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines) == required
    }

    /// The plain variant always confirms; the typed one confirms only after a match.
    static func pressOutcome(typed: Bool, text: String, required: String) -> Outcome {
        (!typed || matches(text, required: required)) ? .confirm : .focusFieldAndShowInstruction
    }
}

/// The body of the Destructive confirm: consequence in `body`, then (typed) the field, the Danger button
/// and a quiet Cancel. Shown inside `.lsSheet`, which supplies the heading and Close.
struct DestructiveConfirm: View {
    let consequence: String
    let confirmKey: String
    var typed = false
    let onConfirm: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var showInstruction = false
    @State private var focusTrigger = 0
    @State private var gate = ConfirmRules.Gate()

    private let required = ConfirmRules.requiredWord
    private var isMatch: Bool { ConfirmRules.matches(text, required: required) }
    private var looksDisabled: Bool { typed && !isMatch }

    /// The instruction, until the typed text matches; nothing otherwise.
    private var dangerHint: String { looksDisabled ? Copy.string("confirm.typeDelete") : String() }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.spacing.s4) {
            Text(consequence)
                .themeFont(.body)
                .foregroundStyle(Theme.color(.ink))
                .fixedSize(horizontal: false, vertical: true)
            if typed {
                LabeledTextField(
                    labelKey: "confirm.typeDelete", text: $text,
                    errorKey: showInstruction && !isMatch ? "confirm.typeDelete" : nil,
                    focusTrigger: focusTrigger, autocapitalization: .characters, disablesAutocorrection: true)
            }
            VStack(spacing: Theme.spacing.s2) {
                Button(action: press) { Text(Copy.string(confirmKey)) }
                    .buttonStyle(.lsDanger(fullWidth: true, looksDisabled: looksDisabled))
                    .accessibilityHint(dangerHint)
                Button { dismiss() } label: { Text(Copy.string("confirm.cancel")) }
                    .buttonStyle(.lsQuiet(fullWidth: true))
            }
        }
        .onChange(of: text) { showInstruction = false }
    }

    private func press() {
        switch ConfirmRules.pressOutcome(typed: typed, text: text, required: required) {
        case .confirm:
            guard gate.tryFire() else { return }
            onConfirm()
            dismiss()
        case .focusFieldAndShowInstruction:
            // The field announces the instruction when it first appears; say it again on every later early press.
            if showInstruction { AccessibilityNotification.Announcement(Copy.string("confirm.typeDelete")).post() }
            showInstruction = true
            focusTrigger += 1
        }
    }
}

extension View {
    /// Asks before destroying data, in a sheet. `consequence` is catalog text; `confirmKey` labels the Danger
    /// button. With `typed`, the Danger button waits for the person to type DELETE.
    func lsDestructiveConfirm(
        isPresented: Binding<Bool>,
        headingKey: String,
        consequence: String,
        confirmKey: String,
        typed: Bool = false,
        onConfirm: @escaping () -> Void
    ) -> some View {
        lsSheet(isPresented: isPresented, headingKey: headingKey) {
            DestructiveConfirm(consequence: consequence, confirmKey: confirmKey, typed: typed, onConfirm: onConfirm)
        }
    }
}
