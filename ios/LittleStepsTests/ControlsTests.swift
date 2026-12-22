import Testing
@testable import LittleSteps

/// The logic and the text of the core controls (Story 26.4): what each control does and what VoiceOver gets.
struct ControlsTests {
    // MARK: StepperRules

    @Test func decrementClampsAtZeroAndAtAMinimum() {
        #expect(StepperRules.decrement(3) == 2)
        #expect(StepperRules.decrement(0) == 0)
        #expect(StepperRules.decrement(5, min: 5) == 5)
        #expect(StepperRules.decrement(6, min: 5) == 5)
    }

    @Test func incrementClampsAtAMaximum() {
        #expect(StepperRules.increment(3) == 4)
        #expect(StepperRules.increment(10, max: 10) == 10)
        #expect(StepperRules.increment(9, max: 10) == 10)
    }

    @Test func pairedViolationIsSucceededOverTried() {
        #expect(StepperRules.pairedViolation(succeeded: 4, tried: 3))
        #expect(!StepperRules.pairedViolation(succeeded: 3, tried: 3))
        #expect(!StepperRules.pairedViolation(succeeded: 0, tried: 0))
    }

    @Test func outOfRangeValuesAreNeverMovedTheWrongWay() {
        // "+" on a value above the maximum would lower it, "−" below the minimum would raise it: the view skips both.
        #expect(StepperRules.increment(12, max: 10) < 12)
        #expect(StepperRules.decrement(-2, min: 0) > -2)
    }

    @Test func pairedSucceededCannotPassTried() {
        // Succeeded 3, Tried 3, "+" on Succeeded (maximum = Tried): stays 3.
        #expect(StepperRules.increment(3, max: 3) == 3)
        #expect(StepperRules.increment(2, max: 3) == 3)
    }

    @Test func pairedLoweringTriedBelowSucceededIsRefused() {
        let refused = PairedStepperRules.decreaseTried(succeeded: 3, tried: 3)
        #expect(refused.tried == 3 && refused.refused)
        let allowed = PairedStepperRules.decreaseTried(succeeded: 2, tried: 3)
        #expect(allowed.tried == 2 && !allowed.refused)
        let atZero = PairedStepperRules.decreaseTried(succeeded: 0, tried: 0)
        #expect(atZero.tried == 0 && !atZero.refused)
    }

    @Test func pairedNormalisedClampsSucceededToTried() {
        #expect(PairedStepperRules.normalised(succeeded: 5, tried: 3) == (3, 3))
        #expect(PairedStepperRules.normalised(succeeded: 2, tried: 3) == (2, 3))
        #expect(PairedStepperRules.normalised(succeeded: -1, tried: -4) == (0, 0))
    }

    // MARK: Stepper text

    @Test func minusAtTheMinimumReadsZeroMinimum() {
        #expect(ControlText.stepperFewer(value: 0, minimum: 0, subject: "minutes") == "0, minimum")
        #expect(ControlText.stepperFewer(value: 5, minimum: 0, subject: "minutes") == "Fewer minutes")
    }

    @Test func plusAtTheMaximumReadsMaximum() {
        #expect(ControlText.stepperMore(value: 10, maximum: 10, subject: "minutes") == "10, maximum")
        #expect(ControlText.stepperMore(value: 4, maximum: 10, subject: "minutes") == "More minutes")
        #expect(ControlText.stepperMore(value: 4, maximum: nil, subject: "minutes") == "More minutes")
    }

    @Test func theUnitKeyNamesTheButtons() {
        #expect(ControlText.subject(unitKey: "unit.minutes", labelKey: "stepper.tried") == "minutes")
        #expect(ControlText.subject(unitKey: nil, labelKey: "stepper.tried") == "tried")
    }

    @Test func theAdjustableValueIsTheNumberWithLimits() {
        #expect(ControlText.stepperValue(value: 4, minimum: 0, maximum: 10) == "4")
        #expect(ControlText.stepperValue(value: 0, minimum: 0, maximum: 10) == "0, minimum")
        #expect(ControlText.stepperValue(value: 10, minimum: 0, maximum: 10) == "10, maximum")
    }

    @Test func theExceedsTriedMessage() {
        #expect(ControlText.exceedsTried(3) == "Can't be more than 3 tried")
    }

    // MARK: Choice selection

    @Test func multiSelectToggles() {
        #expect(ChoiceRules.toggle("a", in: []) == ["a"])
        #expect(ChoiceRules.toggle("a", in: ["a", "b"]) == ["b"])
    }

    // MARK: Toggle and disclosure text

    @Test func favouriteTextAndLabel() {
        #expect(ControlText.favouriteText(isOn: false) == "Favourite")
        #expect(ControlText.favouriteText(isOn: true) == "Favourite ✓")
        #expect(ControlText.favouriteLabel(subject: "Storybook together") == "Favourite Storybook together")
    }

    @Test func helpfulAndHideTextAndLabels() {
        #expect(ControlText.helpfulText() == "Helpful")
        #expect(ControlText.helpfulLabel(subject: "Wait for a turn") == "Helpful: Wait for a turn")
        #expect(ControlText.hideText(isOn: false) == "Hide")
        #expect(ControlText.hideText(isOn: true) == "Hidden ✓")
        #expect(ControlText.hideLabel(subject: "Bubbles") == "Hide Bubbles")
    }

    @Test func disclosureValue() {
        #expect(ControlText.disclosureValue(isExpanded: true) == "Expanded")
        #expect(ControlText.disclosureValue(isExpanded: false) == "Collapsed")
    }

    @Test func fieldHintIsTheError() {
        #expect(ControlText.fieldHint(errorKey: nil) == "")
        #expect(ControlText.fieldHint(errorKey: "error.checkThis") == "Please check this")
    }

    @Test func noControlTextIsMissingFromTheCatalog() {
        let all = [
            ControlText.helpfulText(), ControlText.favouriteText(isOn: true), ControlText.hideText(isOn: true),
            ControlText.stepperFewer(value: 1, minimum: 0, subject: "minutes"), ControlText.disclosureValue(isExpanded: true),
            Copy.string("stepper.trials"), Copy.string("stepper.succeeded"), Copy.string("stepper.tried"), Copy.string("unit.minutes"),
        ]
        for text in all { #expect(!text.hasPrefix("["), "\(text)") }
    }

    // MARK: Reduce Motion

    @Test func reduceMotionRemovesTheAnimation() {
        #expect(Motion.animation(Motion.standard, reduceMotion: true) == nil)
        #expect(Motion.animation(Motion.standard, reduceMotion: false) != nil)
        #expect(Motion.animation(nil, reduceMotion: false) == nil)
    }
}
