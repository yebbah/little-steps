import SwiftUI

/// Succeeded and Tried as two Steppers in one group labelled "Trials". Succeeded cannot pass Tried:
/// "+" on Succeeded at Tried does nothing, and "−" on Tried below Succeeded is refused with an inline
/// message (a glyph and ink text, announced to VoiceOver).
struct PairedStepper: View {
    @Binding var succeeded: Int
    @Binding var tried: Int

    /// The Tried value the refused change would have gone below; nil when there is no message.
    @State private var refusedTried: Int?

    private func decreaseTriedAllowed(_ next: Int) -> Bool {
        !PairedStepperRules.decreaseTried(succeeded: succeeded, tried: tried).refused
    }

    /// Makes a pair set from outside valid (Succeeded never more than Tried).
    private func normalise() {
        let pair = PairedStepperRules.normalised(succeeded: succeeded, tried: tried)
        if pair.tried != tried { tried = pair.tried }
        if pair.succeeded != succeeded { succeeded = pair.succeeded }
    }

    private func refuse() {
        let message = ControlText.exceedsTried(tried)
        refusedTried = tried
        AccessibilityNotification.Announcement(message).post()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.spacing.s3) {
            Text(Copy.string("stepper.trials"))
                .themeFont(.label)
                .foregroundStyle(Theme.color(.ink))
                .accessibilityHidden(true)
            StepperField(labelKey: "stepper.succeeded", value: $succeeded, maximum: tried)
            StepperField(
                labelKey: "stepper.tried",
                value: $tried,
                allowsDecrement: decreaseTriedAllowed,
                onRefusedDecrement: refuse
            )
            if let refusedTried {
                HStack(alignment: .firstTextBaseline, spacing: Theme.spacing.s2) {
                    Image(systemName: "exclamationmark.circle").accessibilityHidden(true)
                    Text(ControlText.exceedsTried(refusedTried))
                }
                .themeFont(.bodySm)
                .foregroundStyle(Theme.color(.ink))
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.string("stepper.trials"))
        .onChange(of: succeeded) { refusedTried = nil }
        .onChange(of: tried) {
            refusedTried = nil
            normalise()
        }
        .onAppear { normalise() }
        .lsAnimation(value: refusedTried)
    }
}
