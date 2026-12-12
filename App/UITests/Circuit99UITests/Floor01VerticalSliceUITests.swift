import XCTest

final class Floor01VerticalSliceUITests: XCTestCase {
    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = false
    }

    @MainActor
    private func launchApp(storeName: String, fresh: Bool, reduceMotion: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        var args = ["-UITestStoreName", storeName]
        if fresh {
            args.append("-UITestFreshStore")
        }
        if reduceMotion {
            args.append("-UITestReduceMotion")
        }
        app.launchArguments = args
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
        return app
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

        for _ in 0..<6 {
            let currentValueString = (slider.value as? String) ?? ""
            if currentValueString == "\(targetOhms) ohms" {
                return
            }

            let parsedCurrent = parseLeadingInteger(from: currentValueString)
            let desiredOhms: Double
            if let current = parsedCurrent, current != targetOhms {
                let delta = targetOhms - current
                desiredOhms = Double(current) + Double(delta)
            } else {
                desiredOhms = Double(targetOhms)
            }

            let fraction = min(1.0, max(0.0, (desiredOhms - Double(minOhms)) / span))
            let xOffset = (thumbDiameter * 0.5) + fraction * usableWidth
            let normalizedX = min(0.98, max(0.02, xOffset / max(1.0, Double(frame.width))))

            let coordinate = slider.coordinate(
                withNormalizedOffset: CGVector(dx: normalizedX, dy: trackNormalizedY)
            )
            coordinate.tap()
        }

        XCTAssertEqual(slider.value as? String, "\(targetOhms) ohms")
    }

    private func parseLeadingInteger(from text: String) -> Int? {
        let digits = text.prefix(while: { $0.isNumber })
        return Int(digits)
    }

    @MainActor
    func testFloor01EndToEndDiagnosticsHintsCompletionAndFloor02Guard() {
        let app = launchApp(storeName: "Floor01VerticalSlice", fresh: true)

        let ascendButton = app.buttons["elevator.ascendButton"]
        XCTAssertTrue(ascendButton.waitForExistence(timeout: 5))
        ascendButton.tap()

        XCTAssertTrue(app.staticTexts["challenge.topicTitle"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["challenge.topicTitle"].label, "OHM'S LAW")
        XCTAssertEqual(app.staticTexts["challenge.floorLabel"].label, "FLOOR 01")
        XCTAssertEqual(
            app.staticTexts["challenge.instructionText"].label,
            "Set the resistance to deliver 3 A."
        )
        XCTAssertTrue(app.staticTexts["challenge.timerLabel"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["challenge.schematicCanvas"].exists)

        let readoutPill = app.descendants(matching: .any)["challenge.liveReadoutPill"]
        XCTAssertTrue(readoutPill.waitForExistence(timeout: 3))
        XCTAssertEqual(readoutPill.label, "I = 1.00 A")

        let slider = app.descendants(matching: .any)["challenge.resistanceSlider"]
        XCTAssertEqual(slider.value as? String, "12 ohms")

        // Move slider to 8 Ω and verify live readout updates to 1.50 A.
        setResistanceSlider(in: app, toOhms: 8)
        XCTAssertEqual(readoutPill.label, "I = 1.50 A")

        // Submit non-target value -> restrained amber diagnostic appears and slider value stays intact.
        let submitButton = app.buttons["challenge.primaryActionButton"]
        ensureVisible(submitButton, in: app)
        submitButton.tap()

        let diagnosticBanner = app.descendants(matching: .any)["challenge.diagnosticBanner"]
        XCTAssertTrue(diagnosticBanner.waitForExistence(timeout: 3))
        XCTAssertFalse(diagnosticBanner.label.localizedCaseInsensitiveContains("Wrong"))
        XCTAssertEqual(slider.value as? String, "8 ohms")

        // Open Engineer's Notes and reveal Tier 1 hint.
        let hintToggle = app.buttons["challenge.hintToggleButton"]
        ensureVisible(hintToggle, in: app)
        hintToggle.tap()

        let revealHintButton = app.buttons["challenge.revealHintButton"]
        XCTAssertTrue(revealHintButton.waitForExistence(timeout: 3))
        ensureVisible(revealHintButton, in: app)
        revealHintButton.tap()
        XCTAssertTrue(app.staticTexts["TIER 01 · INTUITION"].waitForExistence(timeout: 3))

        // Slide to 4 Ω -> live readout updates to 3.00 A -> tap RESTORE POWER -> Cleared (2 stars).
        setResistanceSlider(in: app, toOhms: 4)
        XCTAssertEqual(readoutPill.label, "I = 3.00 A")

        ensureVisible(submitButton, in: app)
        submitButton.tap()

        XCTAssertTrue(app.staticTexts["Cleared."].waitForExistence(timeout: 5))
        XCTAssertEqual(app.otherElements["completion.starsRating"].label, "2 of 3 stars earned")
        let conceptBadge = app.staticTexts["completion.conceptBadge"]
        XCTAssertEqual(conceptBadge.label, "OHM'S LAW · VERIFIED")
        XCTAssertFalse(conceptBadge.label.localizedCaseInsensitiveContains("MASTERED"))
        XCTAssertTrue(app.staticTexts["V = IR"].exists)
        XCTAssertTrue(app.staticTexts["R = 12 V / 3 A = 4 Ω"].exists)

        let nextFloorButton = app.buttons["completion.nextFloorButton"]
        XCTAssertTrue(nextFloorButton.exists)
        XCTAssertFalse(nextFloorButton.isEnabled)

        // Return to Elevator: verify 02 ↑ and 1 / 99 FLOORS DISCOVERED.
        app.buttons["completion.elevatorButton"].tap()
        XCTAssertTrue(app.buttons["elevator.ascendButton"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.otherElements["elevator.floorIndicator"].label, "Floor 02")
        XCTAssertEqual(app.staticTexts["elevator.progressLabel"].label, "1 / 99 FLOORS DISCOVERED")

        // Attempting to ascend onto unlocked-but-unimplemented Floor 02 stays safely on Elevator.
        app.buttons["elevator.ascendButton"].tap()
        XCTAssertFalse(app.staticTexts["challenge.topicTitle"].exists)
        XCTAssertTrue(app.staticTexts["elevator.statusNotice"].waitForExistence(timeout: 3))

        // Directory shows Floor 01 completed with 2 stars and Floor 02 Current, blocking entry cleanly.
        app.buttons["elevator.directoryButton"].tap()
        XCTAssertTrue(app.buttons["directory.closeButton"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["directory.floor.01"].label.contains("Completed, 2 of 3 stars"))
        XCTAssertTrue(app.buttons["directory.floor.02"].label.contains("Current floor"))

        app.buttons["directory.floor.02"].tap()
        XCTAssertTrue(app.buttons["directory.closeButton"].exists)
        let directoryNotice = app.descendants(matching: .any).matching(
            NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS[c] %@", "Diagnostic:", "Floor 02")
        ).firstMatch
        XCTAssertTrue(directoryNotice.waitForExistence(timeout: 3))
    }

    @MainActor
    func testThreeStarFirstClearAndSeededReplayPreservesBestStars() {
        let app = launchApp(storeName: "Floor01Replay", fresh: true, reduceMotion: true)

        app.buttons["elevator.ascendButton"].tap()
        XCTAssertTrue(app.staticTexts["challenge.topicTitle"].waitForExistence(timeout: 5))

        setResistanceSlider(in: app, toOhms: 4)
        XCTAssertEqual(app.descendants(matching: .any)["challenge.liveReadoutPill"].label, "I = 3.00 A")

        app.buttons["challenge.primaryActionButton"].tap()
        XCTAssertTrue(app.staticTexts["Cleared."].waitForExistence(timeout: 5))
        XCTAssertEqual(app.otherElements["completion.starsRating"].label, "3 of 3 stars earned")

        // Replay loads a fresh seeded non-canonical puzzle at 00:00.
        app.buttons["completion.replayButton"].tap()
        XCTAssertTrue(app.staticTexts["challenge.topicTitle"].waitForExistence(timeout: 5))
        let instruction = app.staticTexts["challenge.instructionText"].label
        XCTAssertTrue(
            app.staticTexts["challenge.timerLabel"].label == "00:00"
                || app.staticTexts["challenge.timerLabel"].label == "00:01"
        )

        let readoutPill = app.descendants(matching: .any)["challenge.liveReadoutPill"]
        let slider = app.descendants(matching: .any)["challenge.resistanceSlider"]
        let initialCurrent = parseReadoutAmperes(from: readoutPill.label)
        let initialOhms = parseLeadingInteger(from: (slider.value as? String) ?? "")

        // Reveal a hint so this replay earns 2 stars, then solve using Ohm's Law (V = I_init * R_init).
        app.buttons["challenge.hintToggleButton"].tap()
        XCTAssertTrue(app.buttons["challenge.revealHintButton"].waitForExistence(timeout: 3))
        ensureVisible(app.buttons["challenge.revealHintButton"], in: app)
        app.buttons["challenge.revealHintButton"].tap()
        app.buttons["challenge.hintToggleButton"].tap()

        if let targetAmperes = parseTargetAmperes(from: instruction),
           let initialCurrent,
           let initialOhms {
            let expectedReadout = String(format: "I = %.2f A", locale: Locale(identifier: "en_US_POSIX"), targetAmperes)
            let computedOhms = Int(((initialCurrent * Double(initialOhms)) / targetAmperes).rounded())
            let clampedTarget = min(24, max(1, computedOhms))
            setResistanceSlider(in: app, toOhms: clampedTarget)

            if readoutPill.label != expectedReadout {
                for candidateOhms in 1...24 {
                    setResistanceSlider(in: app, toOhms: candidateOhms)
                    if readoutPill.label == expectedReadout {
                        break
                    }
                }
            }

            let submitButton = app.buttons["challenge.primaryActionButton"]
            ensureVisible(submitButton, in: app)
            submitButton.tap()
            XCTAssertTrue(app.staticTexts["Cleared."].waitForExistence(timeout: 5))
            XCTAssertEqual(app.otherElements["completion.starsRating"].label, "2 of 3 stars earned")

            app.buttons["completion.elevatorButton"].tap()
            XCTAssertTrue(app.buttons["elevator.directoryButton"].waitForExistence(timeout: 5))
            app.buttons["elevator.directoryButton"].tap()
            XCTAssertTrue(app.buttons["directory.floor.01"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.buttons["directory.floor.01"].label.contains("Completed, 3 of 3 stars"))
        }
    }

    @MainActor
    func testMidChallengeExitAndTerminateResumesExactStateAcrossRelaunch() {
        let storeName = "Floor01Resume"
        var app = launchApp(storeName: storeName, fresh: true)

        app.buttons["elevator.ascendButton"].tap()
        XCTAssertTrue(app.staticTexts["challenge.topicTitle"].waitForExistence(timeout: 5))

        setResistanceSlider(in: app, toOhms: 6)
        XCTAssertEqual(app.descendants(matching: .any)["challenge.liveReadoutPill"].label, "I = 2.00 A")

        app.buttons["challenge.hintToggleButton"].tap()
        XCTAssertTrue(app.buttons["challenge.revealHintButton"].waitForExistence(timeout: 3))
        ensureVisible(app.buttons["challenge.revealHintButton"], in: app)
        app.buttons["challenge.revealHintButton"].tap()
        XCTAssertTrue(app.staticTexts["TIER 01 · INTUITION"].waitForExistence(timeout: 3))

        app.buttons["challenge.elevatorButton"].tap()
        XCTAssertTrue(app.buttons["elevator.ascendButton"].waitForExistence(timeout: 5))

        // Terminate and relaunch from disk store without -UITestFreshStore.
        app.terminate()
        app = launchApp(storeName: storeName, fresh: false)

        app.buttons["elevator.ascendButton"].tap()
        XCTAssertTrue(app.staticTexts["challenge.topicTitle"].waitForExistence(timeout: 5))

        let resumedSlider = app.descendants(matching: .any)["challenge.resistanceSlider"]
        XCTAssertEqual(resumedSlider.value as? String, "6 ohms")
        XCTAssertEqual(app.descendants(matching: .any)["challenge.liveReadoutPill"].label, "I = 2.00 A")

        let hintToggle = app.buttons["challenge.hintToggleButton"]
        ensureVisible(hintToggle, in: app)
        XCTAssertTrue((hintToggle.value as? String)?.contains("1 of 3 hints revealed") == true)
        hintToggle.tap()
        XCTAssertTrue(app.staticTexts["TIER 01 · INTUITION"].waitForExistence(timeout: 3))
    }

    @MainActor
    func testRapidDoubleTapsDebounceSafely() {
        let app = launchApp(storeName: "Floor01Debounce", fresh: true)

        let ascendButton = app.buttons["elevator.ascendButton"]
        XCTAssertTrue(ascendButton.waitForExistence(timeout: 5))
        let ascendCenter = ascendButton.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).screenPoint
        let ascendScreenTap = app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: ascendCenter.x, dy: ascendCenter.y))
        ascendScreenTap.doubleTap()

        XCTAssertTrue(app.staticTexts["challenge.topicTitle"].waitForExistence(timeout: 5))
        setResistanceSlider(in: app, toOhms: 4)

        let submitButton = app.buttons["challenge.primaryActionButton"]
        ensureVisible(submitButton, in: app)
        let submitCenter = submitButton.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).screenPoint
        let submitScreenTap = app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: submitCenter.x, dy: submitCenter.y))
        submitScreenTap.doubleTap()

        XCTAssertTrue(app.staticTexts["Cleared."].waitForExistence(timeout: 5))
        XCTAssertEqual(app.otherElements["completion.starsRating"].label, "3 of 3 stars earned")
    }

    private func parseTargetAmperes(from instruction: String) -> Double? {
        // Matches e.g. "Set the resistance to deliver 2.5 A."
        let tokens = instruction.split(separator: " ")
        for (index, token) in tokens.enumerated() where token.hasPrefix("A") && index > 0 {
            if let value = Double(tokens[index - 1]) {
                return value
            }
        }
        return nil
    }

    private func parseReadoutAmperes(from readout: String) -> Double? {
        // Matches e.g. "I = 1.00 A"
        let tokens = readout.split(separator: " ")
        for (index, token) in tokens.enumerated() where token == "A" && index > 0 {
            if let value = Double(tokens[index - 1]) {
                return value
            }
        }
        return nil
    }
}
