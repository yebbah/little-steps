import XCTest

/// A scripted walk through the app (spine AD-18). It grows with each epic; Story 26.6 adds the tabs,
/// Settings and the gallery. Run with the LittleStepsTour scheme; it is not part of the unit tests.
final class TourTests: XCTestCase {
    @MainActor
    func testLaunchShowsTheRootView() {
        let app = XCUIApplication()
        app.launchArguments = ["-inMemoryStore"]
        app.launch()
        XCTAssertTrue(app.staticTexts["root"].waitForExistence(timeout: 10), "the root view did not appear")
    }
}
