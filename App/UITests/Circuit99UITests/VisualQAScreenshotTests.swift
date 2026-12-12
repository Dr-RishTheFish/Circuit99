import XCTest

final class VisualQAScreenshotTests: XCTestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = false
    }

    @MainActor
    func testCaptureVerticalSliceScreenshots() async throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITestStoreName", "VisualQAVerticalSlice", "-UITestFreshStore"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))

        // 01-elevator.png
        let ascendButton = app.buttons["elevator.ascendButton"]
        XCTAssertTrue(ascendButton.waitForExistence(timeout: 5))
        try await attachScreenshot(named: "01-elevator.png")

        // 02-directory.png
        app.buttons["elevator.directoryButton"].tap()
        let directoryClose = app.buttons["directory.closeButton"]
        XCTAssertTrue(directoryClose.waitForExistence(timeout: 5))
        try await attachScreenshot(named: "02-directory.png")
        directoryClose.tap()
        XCTAssertTrue(ascendButton.waitForExistence(timeout: 5))

        // 03-settings.png
        app.buttons["elevator.settingsButton"].tap()
        let settingsClose = app.buttons["settings.closeButton"]
        XCTAssertTrue(settingsClose.waitForExistence(timeout: 5))
        try await attachScreenshot(named: "03-settings.png")
        settingsClose.tap()
        XCTAssertTrue(ascendButton.waitForExistence(timeout: 5))

        // 04-floor01-initial.png
        ascendButton.tap()
        XCTAssertTrue(app.staticTexts["challenge.topicTitle"].waitForExistence(timeout: 5))
        let readoutPill = app.descendants(matching: .any)["challenge.liveReadoutPill"]
        XCTAssertTrue(readoutPill.waitForExistence(timeout: 3))
        try await attachScreenshot(named: "04-floor01-initial.png")

        // 05-floor01-adjusted.png
        setResistanceSlider(in: app, toOhms: 8)
        XCTAssertEqual(readoutPill.label, "I = 1.50 A")
        try await attachScreenshot(named: "05-floor01-adjusted.png")

        // 06-floor01-incorrect.png
        let submitButton = app.buttons["challenge.primaryActionButton"]
        ensureVisible(submitButton, in: app)
        submitButton.tap()
        XCTAssertTrue(app.descendants(matching: .any)["challenge.diagnosticBanner"].waitForExistence(timeout: 3))
        try await attachScreenshot(named: "06-floor01-incorrect.png")

        // 07-floor01-hint-drawer.png
        let hintToggle = app.buttons["challenge.hintToggleButton"]
        ensureVisible(hintToggle, in: app)
        hintToggle.tap()
        let revealHintButton = app.buttons["challenge.revealHintButton"]
        XCTAssertTrue(revealHintButton.waitForExistence(timeout: 3))
        ensureVisible(revealHintButton, in: app)
        revealHintButton.tap()
        XCTAssertTrue(app.staticTexts["TIER 01 · INTUITION"].waitForExistence(timeout: 3))
        try await attachScreenshot(named: "07-floor01-hint-drawer.png")

        // Collapse hint drawer so 08-floor01-correct frames schematic + 3.00 A cleanly across SE and Pro.
        ensureVisible(hintToggle, in: app)
        hintToggle.tap()

        // 08-floor01-correct.png
        setResistanceSlider(in: app, toOhms: 4)
        XCTAssertEqual(readoutPill.label, "I = 3.00 A")
        try await attachScreenshot(named: "08-floor01-correct.png")

        // 09-completion.png
        ensureVisible(submitButton, in: app)
        submitButton.tap()
        XCTAssertTrue(app.staticTexts["Cleared."].waitForExistence(timeout: 5))
        try await attachScreenshot(named: "09-completion.png")
    }

    @MainActor
    private func attachScreenshot(named filename: String) async throws {
        try await Task.sleep(for: .milliseconds(450))
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = filename
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    private func ensureVisible(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<5 where !element.isHittable {
            app.swipeUp()
        }
        if !element.isHittable {
            for _ in 0..<5 where !element.isHittable {
                app.swipeDown()
            }
        }
    }

    @MainActor
    private func setResistanceSlider(
        in app: XCUIApplication,
        toOhms targetOhms: Int,
        minOhms: Int = 1,
        maxOhms: Int = 24
    ) {
        let slider = app.descendants(matching: .any)["challenge.resistanceSlider"]
        XCTAssertTrue(slider.waitForExistence(timeout: 5))
        ensureVisible(slider, in: app)

        let span = Double(maxOhms - minOhms)
        let frame = slider.frame
        let thumbDiameter: Double = 22.0
        let usableWidth = max(1.0, Double(frame.width) - thumbDiameter)
        let trackNormalizedY = max(0.5, (Double(frame.height) - 22.0) / max(1.0, Double(frame.height)))

        var aimOhms = Double(targetOhms)
        for _ in 0..<6 {
            let currentValueString = (slider.value as? String) ?? ""
            if currentValueString == "\(targetOhms) ohms" {
                return
            }

            if let current = Int(currentValueString.prefix(while: { $0.isNumber })),
               current != targetOhms {
                aimOhms += Double(targetOhms - current) * 0.5
            }

            let fraction = min(1.0, max(0.0, (aimOhms - Double(minOhms)) / span))
            let xOffset = (thumbDiameter * 0.5) + fraction * usableWidth
            let normalizedX = min(0.98, max(0.02, xOffset / max(1.0, Double(frame.width))))

            slider.coordinate(
                withNormalizedOffset: CGVector(dx: normalizedX, dy: trackNormalizedY)
            ).tap()
        }

        XCTAssertEqual(slider.value as? String, "\(targetOhms) ohms")
    }
}
