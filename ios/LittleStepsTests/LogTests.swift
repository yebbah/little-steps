import Foundation
import Testing
@testable import LittleSteps

/// Free text never reaches logs or debug output (spine AD-16).
struct RedactedTextTests {
    @Test func caregiverTextPrintsRedacted() {
        let text = CaregiverText("prefers the blue cup")
        #expect("\(text)" == "[redacted]")
        #expect(String(describing: text) == "[redacted]")
        #expect(String(reflecting: text) == "[redacted]")
        var dumped = ""
        dump(text, to: &dumped)
        #expect(!dumped.contains("blue cup"))
        #expect(text.value == "prefers the blue cup")
    }

    @Test func aiTextPrintsRedacted() {
        let text = AIText("Try two short turns before snack.")
        #expect("\(text)" == "[redacted]")
        #expect(String(describing: text) == "[redacted]")
        #expect(String(reflecting: text) == "[redacted]")
        var dumped = ""
        dump(text, to: &dumped)
        #expect(!dumped.contains("snack"))
        #expect(text.value == "Try two short turns before snack.")
    }

    @Test func redactedInsideCollections() {
        #expect("\([CaregiverText("a secret")])" == "[[redacted]]")
    }

    @Test func loggerCategoriesUseTheAppSubsystem() {
        #expect(Log.subsystem == "app.littlesteps")
    }
}
