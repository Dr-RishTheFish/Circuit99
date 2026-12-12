import XCTest

final class Floors02To08UITests: XCTestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = false
    }

    @MainActor
    func testCanonicalProgressionAcrossFloors02To08WithDiagnosticsAndInputModes() {
        let app = XCUIApplication()
        app.launchArguments = ["-UITestStoreName", "Floors02To08", "-UITestFreshStore", "-UITestReduceMotion"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))

        // Floor 01 -> 4 Ω -> RESTORE POWER -> NEXT FLOOR ↑
        app.buttons["elevator.ascendButton"].tap()
        XCTAssertTrue(app.staticTexts["challenge.topicTitle"].waitForExistence(timeout: 5))
        setSlider(identifier: "challenge.resistanceSlider", in: app, toOhms: 4, minOhms: 1, maxOhms: 24)
        submitAndAdvanceToNextFloor(in: app)

        // Floor 02: Series Circuits (Analysis keypad without ±)
        XCTAssertEqual(app.staticTexts["challenge.floorLabel"].label, "FLOOR 02")
        XCTAssertEqual(app.staticTexts["challenge.topicTitle"].label, "SERIES CIRCUITS")
        XCTAssertFalse(app.descendants(matching: .any)["challenge.liveReadoutPill"].exists)
        XCTAssertFalse(app.buttons["keypad.sign"].isEnabled)

        // Enter 2.67 (parallel formula mistake) -> verify diagnostic does not leak "12" and keeps input.
        tapKeypadSequence(["2", ".", "6", "7"], in: app)
        XCTAssertEqual(app.descendants(matching: .any)["keypad.readout"].label, "2.67 Ω")
        app.buttons["challenge.primaryActionButton"].tap()

        let floor02Banner = app.descendants(matching: .any)["challenge.diagnosticBanner"]
        XCTAssertTrue(floor02Banner.waitForExistence(timeout: 3))
        XCTAssertFalse(floor02Banner.label.contains("12"))
        XCTAssertEqual(app.descendants(matching: .any)["keypad.readout"].label, "2.67 Ω")

        tapKeypadClear(in: app)
        tapKeypadSequence(["1", "2"], in: app)
        submitAndAdvanceToNextFloor(in: app)

        // Floor 03: Parallel Circuits (2 Ω)
        XCTAssertEqual(app.staticTexts["challenge.floorLabel"].label, "FLOOR 03")
        XCTAssertEqual(app.staticTexts["challenge.topicTitle"].label, "PARALLEL CIRCUITS")
        tapKeypadSequence(["2"], in: app)
        submitAndAdvanceToNextFloor(in: app)

        // Floor 04: Electrical Power (Tray selection 6 Ω -> P = 24.0 W)
        XCTAssertEqual(app.staticTexts["challenge.floorLabel"].label, "FLOOR 04")
        XCTAssertEqual(app.staticTexts["challenge.topicTitle"].label, "ELECTRICAL POWER")
        XCTAssertTrue(app.descendants(matching: .any)["challenge.componentTray"].waitForExistence(timeout: 3))
        let floor04Readout = app.descendants(matching: .any)["challenge.liveReadoutPill"]
        XCTAssertEqual(floor04Readout.label, "P = 12.0 W")

        let option6Ohm = app.buttons["tray.option.r-6"]
        ensureVisible(option6Ohm, in: app)
        option6Ohm.tap()
        XCTAssertEqual(floor04Readout.label, "P = 24.0 W")
        submitAndAdvanceToNextFloor(in: app)

        // Floor 05: Voltage Divider (dual sliders -> alternate equivalent ratio R1 = 8, R2 = 4 -> 4.00 V)
        XCTAssertEqual(app.staticTexts["challenge.floorLabel"].label, "FLOOR 05")
        XCTAssertEqual(app.staticTexts["challenge.topicTitle"].label, "VOLTAGE DIVIDER")
        let floor05Readout = app.descendants(matching: .any)["challenge.liveReadoutPill"]
        XCTAssertEqual(floor05Readout.label, "V_out = 6.00 V")

        setSlider(identifier: "challenge.resistanceSlider", in: app, toOhms: 8, minOhms: 2, maxOhms: 24)
        setSlider(identifier: "challenge.slider.R2", in: app, toOhms: 4, minOhms: 2, maxOhms: 24)
        XCTAssertEqual(floor05Readout.label, "V_out = 4.00 V")
        submitAndAdvanceToNextFloor(in: app)

        // Floor 06: Kirchhoff's Current Law (± keypad, expected -3 A)
        XCTAssertEqual(app.staticTexts["challenge.floorLabel"].label, "FLOOR 06")
        XCTAssertEqual(app.staticTexts["challenge.topicTitle"].label, "KIRCHHOFF'S CURRENT LAW")
        XCTAssertTrue(app.buttons["keypad.sign"].isEnabled)

        tapKeypadSequence(["3"], in: app)
        app.buttons["challenge.primaryActionButton"].tap()
        let floor06Banner = app.descendants(matching: .any)["challenge.diagnosticBanner"]
        XCTAssertTrue(floor06Banner.waitForExistence(timeout: 3))
        XCTAssertFalse(floor06Banner.label.contains("-3"))
        XCTAssertEqual(app.descendants(matching: .any)["keypad.readout"].label, "3 A")

        tapKeypadSign(in: app)
        XCTAssertEqual(app.descendants(matching: .any)["keypad.readout"].label, "-3 A")
        submitAndAdvanceToNextFloor(in: app)

        // Floor 07: Kirchhoff's Voltage Law (4 V)
        XCTAssertEqual(app.staticTexts["challenge.floorLabel"].label, "FLOOR 07")
        XCTAssertEqual(app.staticTexts["challenge.topicTitle"].label, "KIRCHHOFF'S VOLTAGE LAW")
        XCTAssertTrue(app.buttons["keypad.sign"].isEnabled)
        tapKeypadSequence(["4"], in: app)
        submitAndAdvanceToNextFloor(in: app)

        // Floor 08: Mixed Circuits (6 Ω)
        XCTAssertEqual(app.staticTexts["challenge.floorLabel"].label, "FLOOR 08")
        XCTAssertEqual(app.staticTexts["challenge.topicTitle"].label, "MIXED CIRCUITS")
        tapKeypadSequence(["6"], in: app)
        app.buttons["challenge.primaryActionButton"].tap()
        XCTAssertTrue(app.staticTexts["Cleared."].waitForExistence(timeout: 5))
    }

    @MainActor
    private func submitAndAdvanceToNextFloor(in app: XCUIApplication) {
        let submit = app.buttons["challenge.primaryActionButton"]
        XCTAssertTrue(submit.waitForExistence(timeout: 3))
        submit.tap()

        XCTAssertTrue(app.staticTexts["Cleared."].waitForExistence(timeout: 5))
        let nextButton = app.buttons["completion.nextFloorButton"]
        XCTAssertTrue(nextButton.waitForExistence(timeout: 3))
        XCTAssertTrue(nextButton.isEnabled)
        nextButton.tap()
        XCTAssertTrue(app.staticTexts["challenge.topicTitle"].waitForExistence(timeout: 5))
    }

    @MainActor
    private func tapKeypadSequence(_ tokens: [String], in app: XCUIApplication) {
        for token in tokens {
            let button: XCUIElement
            if token == "." {
                button = app.buttons["keypad.decimal"]
            } else {
                button = app.buttons["keypad.digit.\(token)"]
            }
            XCTAssertTrue(button.waitForExistence(timeout: 3))
            ensureVisible(button, in: app)
            button.tap()
        }
    }

    @MainActor
    private func tapKeypadSign(in app: XCUIApplication) {
        let sign = app.buttons["keypad.sign"]
        ensureVisible(sign, in: app)
        sign.tap()
    }

    @MainActor
    private func tapKeypadClear(in app: XCUIApplication) {
        let clear = app.buttons["keypad.clear"]
        ensureVisible(clear, in: app)
        clear.tap()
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
