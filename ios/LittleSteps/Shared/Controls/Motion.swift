import SwiftUI

/// Reduce Motion in one place: every control's state change goes through `.lsAnimation(_:value:)`, so
/// none of them animates when the person has turned Reduce Motion on.
enum Motion {
    /// The short ease every control uses when it may animate.
    static let standard: Animation = .easeInOut(duration: Theme.motion.duration)

    /// The animation to use: `nil` (an instant change) when Reduce Motion is on.
    static func animation(_ animation: Animation?, reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : animation
    }
}

private struct MotionModifier<Value: Equatable>: ViewModifier {
    let animation: Animation?
    let value: Value
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(Motion.animation(animation, reduceMotion: reduceMotion), value: value)
    }
}

extension View {
    /// Animates changes of `value`, unless Reduce Motion is on.
    func lsAnimation<Value: Equatable>(_ animation: Animation? = Motion.standard, value: Value) -> some View {
        modifier(MotionModifier(animation: animation, value: value))
    }
}
