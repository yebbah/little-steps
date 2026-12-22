import SwiftUI
import Testing
import UIKit
@testable import LittleSteps

/// Rendered size of each control (Story 26.4), measured by hosting it at 390pt wide. Heights reach the
/// target at `.large`, and a long label makes the control taller at `.accessibility5`, so it wraps, with
/// the width staying within the screen.
@MainActor
struct ControlSizeTests {
    private static let width: CGFloat = 390
    /// A long catalog sentence, used as a long label: its key for controls that take keys, its text for the rest.
    private static let long = "consent.notGiven"
    private static let longText = Copy.string(long)

    private func fitted<V: View>(_ view: V, _ size: DynamicTypeSize) -> CGSize {
        let host = UIHostingController(rootView: view.environment(\.dynamicTypeSize, size))
        return host.sizeThatFits(in: CGSize(width: Self.width, height: .greatestFiniteMagnitude))
    }

    /// Checks the target height at `.large` and the growth and width at `.accessibility5`.
    private func check<V: View>(_ name: String, target: CGFloat, _ make: () -> V) {
        let normal = fitted(make(), .large)
        let big = fitted(make(), .accessibility5)
        #expect(normal.height >= target, "\(name): \(normal.height) < \(target) at .large")
        #expect(big.height > normal.height, "\(name): no taller at AX5 (\(big.height) vs \(normal.height))")
        #expect(big.width <= Self.width, "\(name): \(big.width) wide at AX5")
    }

    private func button<S: ButtonStyle>(_ style: S) -> some View {
        Button {} label: { Text(verbatim: Self.longText) }.buttonStyle(style)
    }

    @Test func buttons() {
        check("primary", target: Theme.target.button) { button(.lsPrimary(fullWidth: true)) }
        check("secondary", target: Theme.target.button) { button(.lsSecondary) }
        check("danger", target: Theme.target.button) { button(.lsDanger) }
        check("quiet", target: Theme.target.min) { button(.lsQuiet) }
    }

    @Test func singleSelectChips() {
        check("single chips", target: Theme.target.min) {
            ChoiceChips(
                legendKey: "settings.theme",
                options: [ChoiceOption(id: 1, labelKey: Self.long, glossKey: "state.ready"), ChoiceOption(id: 2, labelKey: "settings.theme.dark")],
                selection: .constant(1)
            )
        }
    }

    @Test func multiSelectChips() {
        check("multi chips", target: Theme.target.min) {
            ChoiceChips(
                legendKey: "settings.theme",
                options: [ChoiceOption(id: 1, labelKey: Self.long), ChoiceOption(id: 2, labelKey: "settings.theme.dark")],
                selections: .constant([2])
            )
        }
    }

    @Test func stepperField() {
        check("stepper", target: Theme.target.min) {
            StepperField(labelKey: Self.long, unitKey: "unit.minutes", value: .constant(3))
        }
    }

    @Test func stepperStacksAtAccessibilitySizes() {
        let make = { StepperField(labelKey: "stepper.tried", unitKey: "unit.minutes", value: .constant(3)) }
        let row = fitted(make(), .large).height
        let label = fitted(Text(Copy.string("stepper.tried")).themeFont(.label), .large).height
        let stacked = fitted(make(), .accessibility5).height
        #expect(stacked > row + label, "stacked \(stacked) vs row \(row) + label \(label)")
    }

    @Test func pairedStepper() {
        check("paired", target: Theme.target.min * 2) { PairedStepper(succeeded: .constant(1), tried: .constant(2)) }
    }

    @Test func toggles() {
        check("helpful", target: Theme.target.min) { HelpfulToggle(subject: "Storybook together", isOn: .constant(true)) }
        check("favourite", target: Theme.target.min) { FavouriteToggle(subject: "Storybook together", isOn: .constant(true)) }
        check("hide", target: Theme.target.min) { HideToggle(subject: "Storybook together", isOn: .constant(true)) }
    }

    @Test func labeledTextField() {
        check("text field", target: Theme.target.min) {
            LabeledTextField(labelKey: Self.long, placeholderKey: "state.ready", text: .constant(""), errorKey: "error.checkThis")
        }
    }

    @Test func disclosureRow() {
        check("disclosure", target: Theme.target.min) {
            DisclosureRow(titleKey: Self.long, isExpanded: .constant(false)) { Text("state.ready") }
        }
        let open = fitted(DisclosureRow(titleKey: "state.ready", isExpanded: .constant(true)) { Text("state.ready") }, .large)
        let closed = fitted(DisclosureRow(titleKey: "state.ready", isExpanded: .constant(false)) { Text("state.ready") }, .large)
        #expect(open.height > closed.height)
    }
}
