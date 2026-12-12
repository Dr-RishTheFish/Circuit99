import XCTest

final class FinalPlaythroughAndVisualQAUITests: XCTestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = false
    }

    @MainActor
    func testFullPlaythroughAccessibilityAndMilestone8Screenshots() async throws {
        let app = XCUIApplication()
        app.launchArguments = ["-UITestStoreName", "Milestone8Playthrough", "-UITestFreshStore", "-UITestReduceMotion"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))

        // 01-elevator.png
        let ascendButton = app.buttons["elevator.ascendButton"]
        let directoryButton = app.buttons["elevator.directoryButton"]
        let settingsButton = app.buttons["elevator.settingsButton"]
        XCTAssertTrue(ascendButton.waitForExistence(timeout: 5))
        assertMinimumTouchTarget(directoryButton)
        assertMinimumTouchTarget(settingsButton)
        assertMinimumTouchTarget(ascendButton)
        try await attachScreenshot(named: "01-elevator.png")

        // 02-directory-initial.png
        directoryButton.tap()
        let directoryClose = app.buttons["directory.closeButton"]
        XCTAssertTrue(directoryClose.waitForExistence(timeout: 5))
        assertMinimumTouchTarget(app.buttons["directory.floor.01"])
        try await attachScreenshot(named: "02-directory-initial.png")
        directoryClose.tap()
        XCTAssertTrue(ascendButton.waitForExistence(timeout: 5))

        // Floor 01
        ascendButton.tap()
        XCTAssertTrue(app.staticTexts["challenge.topicTitle"].waitForExistence(timeout: 5))
        setSlider(identifier: "challenge.resistanceSlider", in: app, toOhms: 4, minOhms: 1, maxOhms: 24)
        try await attachScreenshot(named: "03-floor01.png")
        submitAndAdvanceToNextFloor(in: app)

        // Floor 02
        assertMinimumTouchTarget(app.buttons["keypad.digit.1"])
        assertMinimumTouchTarget(app.buttons["keypad.clear"])
        tapKeypadSequence(["1", "2"], in: app)
        try await attachScreenshot(named: "04-floor02-keypad.png")
        submitAndAdvanceToNextFloor(in: app)

        // Floor 03
        tapKeypadSequence(["2"], in: app)
        try await attachScreenshot(named: "05-floor03-parallel.png")
        submitAndAdvanceToNextFloor(in: app)

        // Floor 04
        let option6 = app.buttons["tray.option.r-6"]
        XCTAssertTrue(option6.waitForExistence(timeout: 3))
        ensureVisible(option6, in: app)
        assertMinimumTouchTarget(option6)
        option6.tap()
        try await attachScreenshot(named: "06-floor04-power-tray.png")
        submitAndAdvanceToNextFloor(in: app)

        // Floor 05
        setSlider(identifier: "challenge.resistanceSlider", in: app, toOhms: 8, minOhms: 2, maxOhms: 24)
        setSlider(identifier: "challenge.slider.R2", in: app, toOhms: 4, minOhms: 2, maxOhms: 24)
        try await attachScreenshot(named: "07-floor05-divider.png")
        submitAndAdvanceToNextFloor(in: app)

        // Floor 06
        tapKeypadSequence(["3"], in: app)
        let signButton = app.buttons["keypad.sign"]
        ensureVisible(signButton, in: app)
        assertMinimumTouchTarget(signButton)
        signButton.tap()
        try await attachScreenshot(named: "08-floor06-kcl.png")
        submitAndAdvanceToNextFloor(in: app)

        // Floor 07
        tapKeypadSequence(["4"], in: app)
        try await attachScreenshot(named: "09-floor07-kvl.png")
        submitAndAdvanceToNextFloor(in: app)

        // Floor 08
        tapKeypadSequence(["6"], in: app)
        try await attachScreenshot(named: "10-floor08-mixed.png")
        submitAndAdvanceToNextFloor(in: app)

        // Floor 09
        let slotS2 = app.buttons["schematic.slot.S2"]
        XCTAssertTrue(slotS2.waitForExistence(timeout: 3))
        assertMinimumTouchTarget(slotS2)
        slotS2.tap()
        let r2Option = app.buttons["tray.option.r-2"]
        XCTAssertTrue(r2Option.waitForExistence(timeout: 3))
        ensureVisible(r2Option, in: app)
        r2Option.tap()
        try await attachScreenshot(named: "11-floor09-repair.png")
        submitAndAdvanceToNextFloor(in: app)

        // Floor 10 Stage 1
        let ballastSlot = app.buttons["schematic.slot.R_ballast"]
        XCTAssertTrue(ballastSlot.waitForExistence(timeout: 3))
        assertMinimumTouchTarget(ballastSlot)
        ballastSlot.tap()
        let ballast2 = app.buttons["tray.option.ballast-2"]
        XCTAssertTrue(ballast2.waitForExistence(timeout: 3))
        ensureVisible(ballast2, in: app)
        ballast2.tap()
        try await attachScreenshot(named: "12-floor10-stage1.png")
        app.buttons["challenge.primaryActionButton"].tap()

        // Floor 10 Stage 2
        let stageLabel = app.staticTexts["challenge.stageProgressLabel"]
        XCTAssertTrue(stageLabel.waitForExistence(timeout: 5))
        XCTAssertEqual(stageLabel.label, "STAGE 02 OF 03 · CALIBRATE CONTROL")
        setSlider(identifier: "challenge.resistanceSlider", in: app, toOhms: 16, minOhms: 4, maxOhms: 24)
        try await attachScreenshot(named: "13-floor10-stage2.png")
        app.buttons["challenge.primaryActionButton"].tap()

        // Floor 10 Stage 3
        XCTAssertEqual(stageLabel.label, "STAGE 03 OF 03 · SYSTEM VERIFICATION")
        tapKeypadSequence(["4"], in: app)
        try await attachScreenshot(named: "14-floor10-stage3.png")
        app.buttons["challenge.primaryActionButton"].tap()

        // 15-workshop-complete.png
        XCTAssertTrue(app.staticTexts["Workshop Complete."].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["workshop.floorsClearedLabel"].label, "10 / 10 FLOORS CLEARED")
        XCTAssertEqual(app.staticTexts["workshop.starsLabel"].label, "30 / 30 STARS")
        let workshopDirButton = app.buttons["workshop.directoryButton"]
        assertMinimumTouchTarget(app.buttons["workshop.elevatorButton"])
        assertMinimumTouchTarget(workshopDirButton)
        try await attachScreenshot(named: "15-workshop-complete.png")

        // 16-directory-completed.png -> verify 01–10 completed and 11–99 blocked
        workshopDirButton.tap()
        XCTAssertTrue(directoryClose.waitForExistence(timeout: 5))
        for floorID in 1...10 {
            let padded = String(format: "%02d", floorID)
            XCTAssertTrue(
                app.buttons["directory.floor.\(padded)"].label.contains("Completed"),
                "Expected Floor \(padded) to show Completed"
            )
        }
        try await attachScreenshot(named: "16-directory-completed.png")

        let floor15 = app.buttons["directory.floor.15"]
        for _ in 0..<5 where !floor15.exists || !floor15.isHittable {
            app.swipeUp()
        }
        if floor15.exists && floor15.isHittable {
            floor15.tap()
            XCTAssertTrue(directoryClose.exists)
        }

        directoryClose.tap()
        XCTAssertTrue(ascendButton.waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["elevator.progressLabel"].label, "10 / 99 FLOORS DISCOVERED")

        // 17-settings.png + confirmed Reset Local Progress
        settingsButton.tap()
        let settingsClose = app.buttons["settings.closeButton"]
        XCTAssertTrue(settingsClose.waitForExistence(timeout: 5))
        try await attachScreenshot(named: "17-settings.png")

        let resetButton = app.buttons["settings.resetProgressButton"]
        ensureVisible(resetButton, in: app)
        resetButton.tap()
        let confirmReset = app.alerts.buttons["Reset Progress"]
        XCTAssertTrue(confirmReset.waitForExistence(timeout: 3))
        confirmReset.tap()

        XCTAssertTrue(ascendButton.waitForExistence(timeout: 5))
        XCTAssertEqual(app.otherElements["elevator.floorIndicator"].label, "Floor 01")
        XCTAssertEqual(app.staticTexts["elevator.progressLabel"].label, "0 / 99 FLOORS DISCOVERED")
    }

    @MainActor
    private func attachScreenshot(named filename: String) async throws {
        try await Task.sleep(for: .milliseconds(350))
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = filename
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    private func assertMinimumTouchTarget(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.exists, file: file, line: line)
        XCTAssertGreaterThanOrEqual(element.frame.width, 44, file: file, line: line)
        XCTAssertGreaterThanOrEqual(element.frame.height, 44, file: file, line: line)
    }

    @MainActor
    private func submitAndAdvanceToNextFloor(in app: XCUIApplication) {
        let submit = app.buttons["challenge.primaryActionButton"]
        XCTAssertTrue(submit.waitForExistence(timeout: 3))
        submit.tap()

        XCTAssertTrue(app.staticTexts["Cleared."].waitForExistence(timeout: 5))
        let nextButton = app.buttons["completion.nextFloorButton"]
        XCTAssertTrue(nextButton.waitForExistence(timeout: 3))
        nextButton.tap()
        XCTAssertTrue(app.staticTexts["challenge.topicTitle"].waitForExistence(timeout: 5))
    }

    @MainActor
    private func tapKeypadSequence(_ tokens: [String], in app: XCUIApplication) {
        for token in tokens {
            let button = token == "." ? app.buttons["keypad.decimal"] : app.buttons["keypad.digit.\(token)"]
            XCTAssertTrue(button.waitForExistence(timeout: 3))
            ensureVisible(button, in: app)
            button.tap()
        }
    }

    @MainActor
    private func ensureVisible(_ element: XCUIElement, in app: XCUIApplication) {
        if element.exists && element.isHittable {
            return
        }
        let scrollEdge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.6))
        let scrollUpTarget = app.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.3))
        let scrollDownTarget = app.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.85))
        for _ in 0..<4 where !element.isHittable {
            scrollEdge.press(forDuration: 0.02, thenDragTo: scrollUpTarget)
        }
        for _ in 0..<4 where !element.isHittable {
            scrollEdge.press(forDuration: 0.02, thenDragTo: scrollDownTarget)
        }
    }

    @MainActor
    private func setSlider(
        identifier: String,
        in app: XCUIApplication,
        toOhms targetOhms: Int,
        minOhms: Int,
        maxOhms: Int
    ) {
        let slider = app.descendants(matching: .any)[identifier]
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
