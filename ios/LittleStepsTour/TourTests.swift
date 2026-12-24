import XCTest

/// A scripted walk through the app (spine AD-18). It grows with each epic; Story 26.6 adds the tabs,
/// Settings and the gallery, at the default size and at AX5. Story 27.6 adds the demo data screen. Run with the LittleStepsTour scheme; it is not
/// part of the unit tests. VoiceOver itself is not running here: traits, values and labels are read through
/// XCUITest, and the manual VoiceOver passes belong to Epic 24.
final class TourTests: XCTestCase {
    private static let ax5 = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    override func setUp() {
        continueAfterFailure = false
    }

    // MARK: Helpers

    @MainActor
    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-inMemoryStore"] + extra
        app.launch()
        return app
    }

    @MainActor
    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    /// Scrolls the gallery until the centre of `target` is on screen and `target` is hittable (or fails).
    @MainActor
    private func scrollTo(_ target: XCUIElement, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let scroll = app.scrollViews.firstMatch
        let height = app.windows.firstMatch.frame.height
        var tries = 0
        while !(target.exists && target.isHittable), tries < 60 {
            if !target.exists || target.frame.midY > height * 0.7 {
                scroll.swipeUp()
            } else if target.frame.midY < height * 0.2 {
                scroll.swipeDown()
            } else {
                scroll.swipeUp(velocity: .slow)
            }
            tries += 1
        }
        XCTAssertTrue(target.exists && target.isHittable, "\(target) was not reachable", file: file, line: line)
    }

    private struct Area {
        let tab: String
        let id: String
        let title: String
    }

    private static let areas = [
        Area(tab: "Today", id: "today", title: "Today"),
        Area(tab: "Goals", id: "goals", title: "Goals"),
        Area(tab: "Activities", id: "activities", title: "Activities"),
        Area(tab: "Share", id: "share", title: "Share"),
        Area(tab: "Family", id: "family", title: "Family"),
    ]

    /// Taps each tab and checks it is selected and its title is the one heading, first on the screen.
    @MainActor
    private func walkTabs(_ app: XCUIApplication) {
        for area in Self.areas {
            let tab = app.tabBars.buttons[area.tab]
            XCTAssertTrue(tab.waitForExistence(timeout: 10), "no tab \(area.tab)")
            tab.tap()
            XCTAssertTrue(tab.isSelected, "\(area.tab) is not selected")
            let title = app.staticTexts["title.\(area.id)"]
            XCTAssertTrue(title.waitForExistence(timeout: 5), "no title for \(area.tab)")
            XCTAssertEqual(title.label, area.title)
            // The header trait is not readable through XCUITest; the closest property is that the title is
            // the first text on the screen, above the intro line.
            let intro = app.staticTexts.containing(NSPredicate(format: "label ENDSWITH 'will appear here.'")).firstMatch
            XCTAssertTrue(intro.waitForExistence(timeout: 5), "no intro for \(area.tab)")
            XCTAssertLessThan(title.frame.minY, intro.frame.minY, "\(area.tab) title is not above its intro")
        }
    }

    // MARK: Tabs

    @MainActor
    func testTheTabsOpenOnTheirTitles() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["title.today"].waitForExistence(timeout: 10), "Today did not open first")
        XCTAssertTrue(app.tabBars.buttons["Today"].isSelected, "Today is not selected at launch")
        XCTAssertEqual(app.tabBars.buttons.count, 5)
        walkTabs(app)
    }

    // MARK: Settings and the theme

    @MainActor
    func testSettingsChangesTheTheme() {
        let app = launch()
        app.tabBars.buttons["Family"].tap()
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.staticTexts["title.settings"].waitForExistence(timeout: 5), "Settings did not open")
        let probe = element(app, "appearance-probe")
        XCTAssertTrue(probe.waitForExistence(timeout: 5), "no appearance probe")

        // The stored choice survives launches, so start from System whatever an earlier run left.
        let system = app.buttons["System"]
        system.tap()
        XCTAssertTrue(system.isSelected, "the System chip is not selected")
        let systemScheme = probe.value as? String

        let dark = app.buttons["Dark"]
        dark.tap()
        XCTAssertTrue(dark.isSelected, "the Dark chip is not selected")
        XCTAssertEqual(probe.value as? String, "dark")
        let darkStatus = app.staticTexts["Theme set to Dark."]
        XCTAssertTrue(darkStatus.waitForExistence(timeout: 5), "the status line is not shown")

        // A later tap on empty content (after the 0.5s grace) clears the message.
        Thread.sleep(forTimeInterval: 1)
        tapEmptyContent(app)
        XCTAssertTrue(waitForGone(darkStatus), "the status line stayed after a tap on empty content")

        // Popping Settings (Back) clears it as well.
        let light = app.buttons["Light"]
        light.tap()
        XCTAssertTrue(light.isSelected)
        let lightStatus = app.staticTexts["Theme set to Light."]
        XCTAssertTrue(lightStatus.waitForExistence(timeout: 5), "the status line is not shown again")
        Thread.sleep(forTimeInterval: 1)
        app.buttons["Back"].tap()
        XCTAssertTrue(app.staticTexts["title.family"].waitForExistence(timeout: 5), "Back did not return to Family")
        XCTAssertFalse(lightStatus.exists, "the status line stayed after Back")

        // A tab change clears it too.
        app.buttons["Settings"].tap()
        XCTAssertTrue(system.waitForExistence(timeout: 5))
        dark.tap()
        XCTAssertTrue(darkStatus.waitForExistence(timeout: 5))
        app.tabBars.buttons["Goals"].tap()
        XCTAssertTrue(app.staticTexts["title.goals"].waitForExistence(timeout: 5))
        XCTAssertFalse(darkStatus.exists, "the status line stayed after a tab change")

        app.tabBars.buttons["Family"].tap()
        XCTAssertTrue(system.waitForExistence(timeout: 5), "Settings did not stay open on Family")
        system.tap()
        XCTAssertTrue(system.isSelected, "the System chip is not selected")
        XCTAssertTrue(app.staticTexts["Theme set to System."].waitForExistence(timeout: 5))
        XCTAssertEqual(probe.value as? String, systemScheme, "System did not return to the system's scheme")
    }

    /// A tap on a part of the screen with nothing in it (below the content, above the tab bar).
    @MainActor
    private func tapEmptyContent(_ app: XCUIApplication) {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75)).tap()
    }

    // MARK: Demo data (Story 27.6)

    /// `-demo-data -screen data`: the label, a curated Activity the Guardrail dropped, and the flagged prescribed item.
    @MainActor
    func testDemoDataScreenShowsTheLabelADroppedItemAndAFlaggedItem() {
        let app = launch(["-demo-data", "-screen", "data"])
        XCTAssertTrue(app.staticTexts["title.data"].waitForExistence(timeout: 10), "the data screen did not open")
        XCTAssertTrue(app.staticTexts["Demo data"].exists, "no Demo data label")
        XCTAssertTrue(element(app, "demo.label").exists)

        // The records came through the Stores.
        let sunny = element(app, "data.child.nickname")
        XCTAssertTrue(sunny.exists)
        XCTAssertTrue(sunny.label.contains("Sunny"), "the Child Profile is missing")

        // Under the Joint attention Goal, "Bubble watching" is dropped; under the Family it is kept.
        // The block's identifier carries a short Goal ID prefix, so match on its start and end.
        let dropped = app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier BEGINSWITH 'data.guardrail.goal-joint-attention-' AND identifier ENDSWITH '.bubble-watching'")).firstMatch
        scrollTo(dropped, in: app)
        XCTAssertTrue(dropped.label.contains("Bubble watching") && dropped.label.contains("Dropped"), "got \(dropped.label)")
        let kept = element(app, "data.guardrail.family.bubble-watching")
        XCTAssertTrue(kept.exists)
        XCTAssertTrue(kept.label.contains("Kept"), "got \(kept.label)")

        // The sample prescribed item is kept and flagged under that Goal, and not flagged under the Family.
        let flagged = app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier BEGINSWITH 'data.guardrail.goal-joint-attention-' AND identifier ENDSWITH '.prescribed'")).firstMatch
        scrollTo(flagged, in: app)
        XCTAssertTrue(flagged.label.contains("Blow bubbles together"), "got \(flagged.label)")
        XCTAssertTrue(flagged.label.contains("Kept"))
        XCTAssertTrue(flagged.label.contains("Conflicts with a recorded Restriction"), "got \(flagged.label)")
        XCTAssertFalse(element(app, "data.guardrail.family.prescribed").label.contains("Conflicts"))

        // Close returns to the tabs, and the label stays.
        let close = element(app, "data.close")
        var up = 0
        while !close.isHittable, up < 60 { app.scrollViews.firstMatch.swipeDown(); up += 1 }
        close.tap()
        XCTAssertTrue(app.tabBars.buttons["Today"].waitForExistence(timeout: 10), "Close did not return to the tabs")
        for tab in ["Today", "Goals", "Activities", "Share", "Family"] {
            app.tabBars.buttons[tab].tap()
            XCTAssertTrue(app.staticTexts["Demo data"].waitForExistence(timeout: 5), "no Demo data label on \(tab)")
        }
    }

    @MainActor
    func testTheDemoLabelShowsOnTheGallery() {
        let gallery = launch(["-demo-data", "-screen", "gallery"])
        XCTAssertTrue(gallery.staticTexts["gallery.title"].waitForExistence(timeout: 10), "the gallery did not open")
        XCTAssertTrue(gallery.staticTexts["Demo data"].exists, "no Demo data label on the gallery")
    }

    @MainActor
    func testTheTabsHaveNoDemoLabelWithoutDemoData() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["title.today"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["Demo data"].exists, "the label shows without -demo-data")
    }

    // MARK: Gallery at the default size

    @MainActor
    func testGalleryAtTheDefaultSize() {
        let app = launch(["-screen", "gallery"])
        XCTAssertTrue(app.staticTexts["gallery.title"].waitForExistence(timeout: 10), "the gallery did not open")

        // A single-select chip reports selected.
        let chips = element(app, "gallery.chips.single")
        scrollTo(chips, in: app)
        XCTAssertTrue(chips.buttons["Goals"].isSelected, "the selected chip is not selected")
        XCTAssertFalse(chips.buttons["Today"].isSelected)
        chips.buttons["Today"].tap()
        XCTAssertTrue(chips.buttons["Today"].isSelected)
        XCTAssertFalse(chips.buttons["Goals"].isSelected)

        // The Stepper: "−" at 0 says so and leaves 0; swiping up adds one.
        let stepper = element(app, "gallery.stepper.zero")
        scrollTo(stepper, in: app)
        let minus = stepper.buttons["0, minimum"]
        XCTAssertTrue(minus.exists, "the − button is not labelled 0, minimum")
        minus.tap()
        let adjustable = stepper.descendants(matching: .any).matching(NSPredicate(format: "label == 'Tried' AND value != nil AND value != ''")).firstMatch
        XCTAssertTrue(adjustable.exists, "no adjustable Tried element")
        XCTAssertEqual(adjustable.value as? String, "0, minimum")
        stepper.buttons["More tried"].tap()
        XCTAssertEqual(adjustable.value as? String, "1")
        XCTAssertTrue(stepper.buttons["Fewer tried"].exists, "after 1 the − button is labelled Fewer tried")
        // XCUITest has no increment() or decrement() for a custom adjustable element (adjust(toNormalizedSliderPosition:)
        // is for sliders only, and a touch swipe does not reach the adjustable action), so the action itself is not
        // driven here; the "+" and "−" buttons run the same increase and decrease.
        stepper.buttons["Fewer tried"].tap()
        XCTAssertEqual(adjustable.value as? String, "0, minimum")

        // A toggle's value flips when tapped.
        let helpful = element(app, "gallery.toggle.helpful.off")
        scrollTo(helpful, in: app)
        let toggle = helpful.switches.firstMatch.exists ? helpful.switches.firstMatch : helpful.buttons.firstMatch
        let before = toggle.value as? String
        toggle.tap()
        XCTAssertNotEqual(toggle.value as? String, before, "the toggle did not flip")

        // The disclosure row's value changes between Collapsed and Expanded.
        let row = element(app, "gallery.disclosure.dashedCollapsed").buttons.firstMatch
        scrollTo(row, in: app)
        XCTAssertEqual(row.value as? String, "Collapsed")
        row.tap()
        XCTAssertEqual(row.value as? String, "Expanded")

        // The sheet opens on its heading and closes with Close.
        let open = element(app, "gallery.sheet.open")
        scrollTo(open, in: app)
        open.tap()
        XCTAssertTrue(app.staticTexts["Cover before keeping"].waitForExistence(timeout: 5), "the sheet heading is missing")
        app.buttons["Close"].tap()
        XCTAssertTrue(waitForGone(app.staticTexts["Cover before keeping"]), "the sheet did not close")

        // Destructive confirms.
        let count = element(app, "gallery.confirmCount")
        let typed = element(app, "gallery.confirm.typed")
        scrollTo(typed, in: app)
        XCTAssertEqual(count.label, "Confirmations: 0")
        typed.tap()
        let heading = app.staticTexts["Delete everything"]
        XCTAssertTrue(heading.waitForExistence(timeout: 5))
        let danger = app.buttons["Delete everything"]
        danger.tap() // too early
        XCTAssertTrue(heading.exists, "the typed confirm closed before DELETE was typed")
        let field = app.textFields["Type DELETE to confirm"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("DELETE")
        danger.tap()
        XCTAssertTrue(waitForGone(heading), "the typed confirm did not close")
        XCTAssertEqual(count.label, "Confirmations: 1")

        typed.tap()
        XCTAssertTrue(heading.waitForExistence(timeout: 5))
        app.buttons["Cancel"].tap()
        XCTAssertTrue(waitForGone(heading))
        XCTAssertEqual(count.label, "Confirmations: 1", "Cancel changed the count")

        let plain = element(app, "gallery.confirm.plain")
        plain.tap()
        let plainHeading = app.staticTexts["Share"]
        XCTAssertTrue(plainHeading.waitForExistence(timeout: 5))
        app.buttons["Share"].tap()
        XCTAssertTrue(waitForGone(plainHeading))
        XCTAssertEqual(count.label, "Confirmations: 2")
    }

    @MainActor
    private func waitForGone(_ target: XCUIElement, timeout: TimeInterval = 5) -> Bool {
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: target)
        return XCTWaiter().wait(for: [gone], timeout: timeout) == .completed
    }

    // MARK: Gallery and tabs at AX5

    @MainActor
    func testGalleryAtAX5() {
        let app = launch(["-screen", "gallery"] + Self.ax5)
        XCTAssertTrue(app.staticTexts["gallery.title"].waitForExistence(timeout: 10), "the gallery did not open")
        let items = [
            "gallery.section.theme", "gallery.theme.swatches", "gallery.theme.type", "gallery.theme.domains",
            "gallery.section.buttons", "gallery.button.primary", "gallery.button.secondary", "gallery.button.quiet",
            "gallery.button.danger", "gallery.button.dangerDisabled",
            "gallery.section.chips", "gallery.chips.single", "gallery.chips.multi",
            "gallery.section.steppers", "gallery.stepper.zero", "gallery.stepper.max", "gallery.stepper.paired",
            "gallery.section.toggles", "gallery.toggle.helpful.off", "gallery.toggle.helpful.on",
            "gallery.toggle.favourite.off", "gallery.toggle.favourite.on", "gallery.toggle.hide.off", "gallery.toggle.hide.on",
            "gallery.section.textfield", "gallery.textfield.empty", "gallery.textfield.filled", "gallery.textfield.error",
            "gallery.section.disclosure", "gallery.disclosure.dashedCollapsed", "gallery.disclosure.dashedExpanded",
            "gallery.disclosure.solidCollapsed", "gallery.disclosure.solidExpanded",
            "gallery.section.status", "gallery.status.plain", "gallery.status.undo",
            "gallery.section.banners", "gallery.banners",
            "gallery.section.sheet", "gallery.sheet.open",
            "gallery.section.confirm", "gallery.confirm.plain", "gallery.confirm.typed", "gallery.confirmCount",
            "gallery.section.badges", "gallery.badge.careTeam", "gallery.badge.proposed", "gallery.badge.ai",
        ]
        for id in items {
            let target = element(app, id)
            XCTAssertTrue(target.waitForExistence(timeout: 5) || scrollToExists(target, in: app), "\(id) does not exist")
            scrollTo(target, in: app)
        }
        // The typed confirm opens at AX5 and Cancel leaves the count unchanged.
        let typed = element(app, "gallery.confirm.typed")
        scrollTo(typed, in: app)
        typed.tap()
        XCTAssertTrue(app.staticTexts["Delete everything"].waitForExistence(timeout: 5))
        let cancel = app.buttons["Cancel"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 5))
        // The sheet scrolls (and grows to its large detent) at AX5: swipe up from its heading until Cancel is reachable.
        var swipes = 0
        while !cancel.isHittable, swipes < 10 {
            app.staticTexts["Delete everything"].swipeUp()
            swipes += 1
        }
        XCTAssertTrue(cancel.isHittable, "Cancel is not hittable at AX5 after 10 swipes")
        cancel.tap()
        XCTAssertTrue(waitForGone(app.staticTexts["Delete everything"]))
        XCTAssertEqual(element(app, "gallery.confirmCount").label, "Confirmations: 0")

        // The sheet still opens and closes at AX5.
        let open = element(app, "gallery.sheet.open")
        scrollTo(open, in: app)
        open.tap()
        XCTAssertTrue(app.staticTexts["Cover before keeping"].waitForExistence(timeout: 5))
        let close = app.buttons["Close"]
        XCTAssertTrue(close.isHittable, "Close is not hittable at AX5")
        close.tap()
        XCTAssertTrue(waitForGone(app.staticTexts["Cover before keeping"]))

        // Close returns to the tabs, which are walked again at AX5, then Settings.
        let top = element(app, "gallery.close")
        var up = 0
        while !top.isHittable, up < 40 { app.scrollViews.firstMatch.swipeDown(); up += 1 }
        XCTAssertTrue(top.isHittable, "the gallery Close was not reachable after 40 swipes")
        top.tap()
        XCTAssertTrue(app.tabBars.buttons["Today"].waitForExistence(timeout: 10), "Close did not return to the tabs")
        walkTabs(app)

        app.buttons["Settings"].tap()
        let settingsTitle = app.staticTexts["title.settings"]
        XCTAssertTrue(settingsTitle.waitForExistence(timeout: 5), "Settings did not open at AX5")
        XCTAssertTrue(settingsTitle.isHittable, "the Settings title is not hittable at AX5")
        for chip in ["System", "Light", "Dark"] {
            scrollTo(app.buttons[chip], in: app)
        }
    }

    @MainActor
    private func scrollToExists(_ target: XCUIElement, in app: XCUIApplication) -> Bool {
        var tries = 0
        while !target.exists, tries < 40 {
            app.scrollViews.firstMatch.swipeUp()
            tries += 1
        }
        return target.exists
    }
}
