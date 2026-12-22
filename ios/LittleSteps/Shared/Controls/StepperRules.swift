import Foundation

/// The Stepper's rules, with no UI: values clamp at a minimum (0) and an optional maximum, and in a
/// paired Stepper Succeeded can never be more than Tried.
nonisolated enum StepperRules {
    /// One less, never below `min`.
    static func decrement(_ value: Int, min: Int = 0) -> Int {
        Swift.max(min, value - 1)
    }

    /// One more, never above `max` (no upper limit when `max` is nil).
    static func increment(_ value: Int, max: Int? = nil) -> Int {
        guard let max else { return value + 1 }
        return Swift.min(max, value + 1)
    }

    static func isAtMinimum(_ value: Int, min: Int = 0) -> Bool { value <= min }

    static func isAtMaximum(_ value: Int, max: Int?) -> Bool {
        guard let max else { return false }
        return value >= max
    }

    /// True when Succeeded is more than Tried, which a paired Stepper never allows.
    static func pairedViolation(succeeded: Int, tried: Int) -> Bool {
        succeeded > tried
    }
}

/// The rules of a paired Stepper (Succeeded and Tried), with no UI.
nonisolated enum PairedStepperRules {
    /// "−" on Tried: the new Tried, or `refused` when that would put Tried below Succeeded.
    /// At 0 there is nothing to lower, so nothing changes and nothing is refused.
    static func decreaseTried(succeeded: Int, tried: Int) -> (tried: Int, refused: Bool) {
        let next = StepperRules.decrement(tried)
        guard next < tried else { return (tried, false) }
        if StepperRules.pairedViolation(succeeded: succeeded, tried: next) { return (tried, true) }
        return (next, false)
    }

    /// A pair set from outside made valid: both at least 0, and Succeeded no more than Tried.
    static func normalised(succeeded: Int, tried: Int) -> (succeeded: Int, tried: Int) {
        let tried = Swift.max(0, tried)
        return (Swift.min(Swift.max(0, succeeded), tried), tried)
    }
}
