import Foundation

/// The visible and spoken text of the core controls, as small pure functions: the views use these and
/// the tests check them, so the tests see exactly what VoiceOver gets. All text comes from the catalog.
enum ControlText {
    // MARK: Stepper

    /// The noun in "Fewer %@" / "More %@": the unit's catalog text, or the field label in lower case.
    static func subject(unitKey: String?, labelKey: String) -> String {
        if let unitKey { return Copy.string(unitKey) }
        return Copy.string(labelKey).lowercased()
    }

    /// The "−" button's accessibility label: "Fewer minutes", or "0, minimum" at the minimum.
    static func stepperFewer(value: Int, minimum: Int, subject: String) -> String {
        StepperRules.isAtMinimum(value, min: minimum) ? Copy.string("stepper.minimum", value) : Copy.string("stepper.fewer", subject)
    }

    /// The "+" button's accessibility label: "More minutes", or "10, maximum" at the maximum.
    static func stepperMore(value: Int, maximum: Int?, subject: String) -> String {
        StepperRules.isAtMaximum(value, max: maximum) ? Copy.string("stepper.maximum", value) : Copy.string("stepper.more", subject)
    }

    /// The adjustable element's value: the number, with ", minimum" or ", maximum" at a limit.
    static func stepperValue(value: Int, minimum: Int, maximum: Int?) -> String {
        if StepperRules.isAtMinimum(value, min: minimum) { return Copy.string("stepper.minimum", value) }
        if StepperRules.isAtMaximum(value, max: maximum) { return Copy.string("stepper.maximum", value) }
        return String(value)
    }

    /// The inline message under a paired Stepper when Tried cannot go lower.
    static func exceedsTried(_ tried: Int) -> String {
        Copy.string("stepper.exceedsTried", tried)
    }

    // MARK: Toggles

    static func helpfulText() -> String { Copy.string("toggle.helpful") }
    static func favouriteText(isOn: Bool) -> String {
        if isOn { return Copy.string("toggle.favouriteOn") }
        return Copy.string("toggle.favourite")
    }

    static func hideText(isOn: Bool) -> String {
        if isOn { return Copy.string("toggle.hidden") }
        return Copy.string("toggle.hide")
    }

    /// Accessibility labels that include the subject (an activity, a tip): "Favourite Storybook together".
    static func helpfulLabel(subject: String) -> String { Copy.string("toggle.helpfulLabel", subject) }
    static func favouriteLabel(subject: String) -> String { Copy.string("toggle.favouriteLabel", subject) }
    static func hideLabel(subject: String) -> String { Copy.string("toggle.hideLabel", subject) }

    // MARK: Disclosure and text field

    static func disclosureValue(isExpanded: Bool) -> String {
        if isExpanded { return Copy.string("control.expanded") }
        return Copy.string("control.collapsed")
    }

    /// The text field's accessibility hint: its error text, or none.
    static func fieldHint(errorKey: String?) -> String {
        errorKey.map { Copy.string($0) } ?? ""
    }
}
